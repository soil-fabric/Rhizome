Extension { #name : 'RZNode' }

{ #category : '*Rhizome-Discovery' }
RZNode >> announceServices [
	"Publish what this node serves and where - one gossip state per service, keyed
	under the service namespace.

	One key per service rather than one list of them, because a GossipApplicationState
	carries its own version and a partial delta over #applicationStatesAfterVersion:
	then travels only the service that moved. A list would travel whole, every time.

	The price is that a key cannot be taken back: GossipEndpointState has no
	counterpart to #applicationStateAt:put:, so a service that stops being offered
	stands until the image restarts and its new incarnation replaces the state
	wholesale. While one container is one service, that case does not arise."

	self services keysAndValuesDo: [ :name :endpoint |
		gossiper stateAt: (self class serviceKeyFor: name) put: endpoint ]
]

{ #category : '*Rhizome-Discovery' }
RZNode >> busy: anInteger [
	"Say how busy this image is, as a whole number from 0 (idle) to 10 (saturated).
	Working the number out is not Rhizome's business; this only carries it.

	Under a key of its own, not folded into #openDatabasesKey: a gossip state has its
	own version, so a partial delta carries only the value that moved. A load that
	changes every few seconds then does not drag the open-databases map along.

	Saying the same value again is silent, for the reason #hasOpenDatabases: gives -
	the caller measures on a timer and mostly the number has not moved. Unlike that
	one there is no copy of the last value on the node (Rhizome-Core names nothing
	from Gossip, and a busy value is not part of its model), so the comparison is
	against what is already published."

	| published |
	(anInteger isInteger and: [ anInteger between: 0 and: 10 ]) ifFalse: [
		^ self error: 'busy is a whole number from 0 to 10, not ' , anInteger printString ].
	published := gossiper
		             valueOfKey: self class busyKey
		             atMember: gossiper localEndpoint
		             ifAbsent: [ nil ].
	(published notNil and: [ published = anInteger ]) ifTrue: [ ^ self ].
	gossiper stateAt: self class busyKey put: anInteger
]

{ #category : '*Rhizome-Discovery' }
RZNode >> candidatesByLoadServing: aServiceName [
	"Where the nodes that serve that service can be reached, whatever machine they
	are on: 'address:port' -> busy value, least busy first, only those heard of
	within #freshness. From memory; empty without a gossiper."

	^ gossiper
		  ifNil: [ #(  ) ]
		  ifNotNil: [ self discovery candidatesByLoadServing: aServiceName within: self freshness ]
]

{ #category : '*Rhizome-Discovery' }
RZNode >> candidatesByLoadServing: aServiceName onHost: aHostName [
	"As #candidatesByLoadServing:, on that machine only."

	^ gossiper
		  ifNil: [ #(  ) ]
		  ifNotNil: [
			  self discovery
				  candidatesByLoadServing: aServiceName
				  onHost: aHostName
				  within: self freshness ]
]

{ #category : '*Rhizome-Discovery' }
RZNode >> configureFrom: aDictionary [
	"Take from the `rhizome` section of a configuration, handed in as a dictionary
	with string keys, what this node knows, and leave the rest: an unknown key is
	read past, a missing one changes nothing. Rhizome reads no file and no
	environment variable; whoever has the configuration hands it over.

	- 'seeds': where gossip starts asking, a line as #seedsFromConfiguration:
	  reads it, or a collection of such entries. Needs a gossiper.
	- 'hosts': the machines of the deployment, a collection of names or one line
	  with the names separated by commas; see #hostNames.
	- 'freshness': seconds, how recently a member must have been heard from to
	  count; see #freshness.
	- 'gossipProtocol': which protocol the gossiper speaks, 'legacy' or
	  'scuttlebutt' (Gossiper>>protocolName:). Absent, the gossiper keeps the one it
	  has, which is legacy until it is told. An unknown name is an error here.
	- 'cluster': the cluster the gossiper belongs to (Gossiper>>cluster:), a string.
	  The legacy protocol does not name it; scuttlebutt throws away what names
	  another.
	The last two need a gossiper and have to be set before it runs."

	| seedNames hostList seconds protocolName clusterName |
	protocolName := self textFrom: (aDictionary at: 'gossipProtocol' ifAbsent: [ nil ]).
	clusterName := self textFrom: (aDictionary at: 'cluster' ifAbsent: [ nil ]).
	(protocolName isNil and: [ clusterName isNil ]) ifFalse: [
		gossiper ifNil: [
			^ self error: 'a gossip protocol or cluster was configured, but this node has no gossiper' ].
		protocolName ifNotNil: [ gossiper protocolName: protocolName asSymbol ].
		clusterName ifNotNil: [ gossiper cluster: clusterName ] ].
	seedNames := self namesFrom: (aDictionary at: 'seeds' ifAbsent: [ nil ]).
	seedNames isEmpty ifFalse: [
		gossiper ifNil: [ ^ self error: 'seeds were configured, but this node has no gossiper' ].
		self seedsFromConfiguration: ((seedNames collect: #asString) joinUsing: ',') ].
	hostList := self namesFrom: (aDictionary at: 'hosts' ifAbsent: [ nil ]).
	hostList isEmpty ifFalse: [ self hostNames: hostList ].
	seconds := aDictionary at: 'freshness' ifAbsent: [ nil ].
	seconds isNumber ifTrue: [ self freshness: seconds seconds ]
]

{ #category : '*Rhizome-Discovery' }
RZNode >> hasOpenDatabases: aDictionaryOfIdsAndRoles [
	"Say which databases this image currently holds open and in which role - all of
	them, every time, not what changed.

	The role is the one actually being played, not the rank this node would have for
	that id. The rank is a function of the id and the membership and every reader
	works it out for itself (RZRendezvousHashingStrategy>>hostNamesForKey: answers
	the three in order); publishing it again would say nothing. What cannot be worked
	out is that a node is acting as primary for something it is only ranked second
	for - and after a failover that is exactly what has happened.

	One key holding a map rather than one key per role. A promotion is then a single
	value with a single version: the entry changes its role and no reader ever sees
	the database in two roles or in none. Across keys gossip promises nothing, so
	three lists would have a window in which exactly the state one is looking for -
	two primaries - is indistinguishable from the moment of a correct handover.

	State, not events, which is what gossip is for: a member that misses a round
	misses nothing, because the next one carries the whole answer again. It also
	means the cost is bounded by how often a round happens, not by how often a
	database opens - a busy image that opens and closes a hundred times between two
	rounds sends one map.

	*What it costs*, measured on 2026-09-25: about 37 bytes per database and member,
	on top of 62 for the key itself. An ACK with the full delta of 11 members, each
	holding two databases open, is 4468 B against 3005 B without. The ceiling is the
	datagram: 65507 B works out to roughly 150 open databases per image at 11
	members. Nobody is near that - alpha runs at two - but whoever raises it should
	know where it ends."

	"Saying the same thing again is not saying anything, and it is worth one
	comparison to keep it that way: the caller is the registry's hot path, it answers
	for every request, and mostly nothing has changed. A state whose version moves
	for nothing lands in every partial delta for nothing."

	self openDatabases = aDictionaryOfIdsAndRoles ifTrue: [ ^ self ].
	self openDatabases: aDictionaryOfIdsAndRoles.
	gossiper
		stateAt: self class openDatabasesKey
		put: aDictionaryOfIdsAndRoles
]

{ #category : '*Rhizome-Discovery' }
RZNode >> discovery [
	^ RZDiscovery on: gossiper
]

{ #category : '*Rhizome-Discovery' }
RZNode >> endpointsServing: aServiceName [
	"Who serves that service, as an ordered list of endpoints, 'address:port' as the
	service publishes it: the nodes of the service by load, least busy first. A
	list and not one, so that a caller whose first choice is dead takes the next.
	From memory; empty without a gossiper. Nothing in it is a decision about this
	image - that is RZRouting."

	^ (self candidatesByLoadServing: aServiceName) collect: #key
]

{ #category : '*Rhizome-Discovery' }
RZNode >> endpointsServing: aServiceName forKey: aString [
	"Who serves that service for that key, as an ordered list of endpoints without
	duplicates: first the nodes that say they hold the key open, the one playing
	primary before the others; then the nodes on the host ranked first for the key,
	by load; then those on the hosts behind it, in rank order, each host by load.
	Only nodes heard of within #freshness. Without a host list the hosts the service
	is on are ranked instead.

	The open ones come from gossip, which lags behind: for a caller from outside
	that is a hint, since the target hands the request on at worst once. The list
	does not contain the case 'open it here' and is no decision of this image's own;
	RZRouting does not read it. From memory; empty without a gossiper."

	| discovery ordered hosts |
	gossiper ifNil: [ ^ #(  ) ].
	discovery := self discovery.
	ordered := OrderedCollection new.
	(discovery
		 endpointsWithDatabaseOpen: aString
		 serving: aServiceName
		 within: self freshness) do: [ :each | ordered addIfNotPresent: each ].
	hosts := self hostNames ifEmpty: [
		         discovery hostsOfService: aServiceName within: self freshness ].
	hosts ifNotEmpty: [
		(self ranking rankHostNames: hosts forKey: aString) do: [ :host |
			(self candidatesByLoadServing: aServiceName onHost: host) do: [ :each |
				ordered addIfNotPresent: each key ] ] ].
	^ ordered asArray
]

{ #category : '*Rhizome-Discovery' }
RZNode >> gossipEndpoint [
	"This node's identity in the discovery: address plus the gossiper's port."
	^ gossiper localEndpoint
]

{ #category : '*Rhizome-Discovery' }
RZNode >> gossiper [
	^ gossiper
]

{ #category : '*Rhizome-Discovery' }
RZNode >> gossiper: aGossiper [
	"Take the gossiper and tell it which address to publish. Left to itself a
	GossipServer resolves its own address through NetNameResolver, which answers
	whatever the machine calls itself - not necessarily the address the others can
	reach. The host knows the address this node is published under; which port the
	server binds stays the gossiper's own business."
	gossiper := aGossiper.
	gossiper address: self publishedAddress.
	^ gossiper
]

{ #category : '*Rhizome-Discovery' }
RZNode >> hostsOfService: aServiceName [
	"The machines that serve that service, each once, ordered by name, from the
	members heard of within #freshness. Empty without a gossiper."

	^ gossiper
		  ifNil: [ #(  ) ]
		  ifNotNil: [ self discovery hostsOfService: aServiceName within: self freshness ]
]

{ #category : '*Rhizome-Discovery' }
RZNode >> members [
	"Every node of the cluster this node has heard of, as gossip endpoints, its own
	included. Empty without a gossiper."

	^ gossiper
		  ifNil: [ #(  ) ]
		  ifNotNil: [ self discovery members ]
]

{ #category : '*Rhizome-Discovery' }
RZNode >> membersOffering: aServiceName [
	"The nodes that serve that service, whenever they were last heard of; see
	#membersOffering:within: for the fresh ones. Empty without a gossiper."

	^ gossiper
		  ifNil: [ #(  ) ]
		  ifNotNil: [ self discovery membersOffering: aServiceName ]
]

{ #category : '*Rhizome-Discovery' }
RZNode >> membersOffering: aServiceName within: aDuration [
	^ gossiper
		  ifNil: [ #(  ) ]
		  ifNotNil: [ self discovery membersOffering: aServiceName within: aDuration ]
]

{ #category : '*Rhizome-Discovery' }
RZNode >> membersWithDatabaseOpen: anId [
	"The nodes that say, through gossip, that they hold that database open, in
	whatever role: a hint, for it lags behind what is open. Empty without a
	gossiper."

	^ gossiper
		  ifNil: [ #(  ) ]
		  ifNotNil: [ self discovery membersWithDatabaseOpen: anId ]
]

{ #category : '*Rhizome-Discovery' }
RZNode >> namesFrom: anObject [
	"A list of names as a configuration gives it: nil, a line with the names
	separated by commas, or a collection of them. Spaces around a name and empty
	entries are dropped."

	anObject ifNil: [ ^ #(  ) ].
	^ ((anObject isString
		    ifTrue: [ $, split: anObject ]
		    ifFalse: [ anObject collect: #asString ]) collect: #trimBoth)
		  reject: #isEmpty
]

{ #category : '*Rhizome-Discovery' }
RZNode >> publishedAddress [
	"The address the others are told about, taken from the host rather than from
	the machine's own idea of its name."
	^ NetNameResolver addressForName: self host address
]

{ #category : '*Rhizome-Discovery' }
RZNode >> seeds [
	"Where this node starts asking. Answers gossip endpoints."
	^ gossiper seedNodes
]

{ #category : '*Rhizome-Discovery' }
RZNode >> seeds: aCollectionOfEndpoints [
	"Configured, not discovered: these are only the endpoints gossip turns to
	first. A node may be in its own seed list; gossip leaves itself out when it
	picks whom to talk to."
	gossiper seedNodes: aCollectionOfEndpoints
]

{ #category : '*Rhizome-Discovery' }
RZNode >> seedsFromConfiguration: aString [
	self seeds: (RZDiscovery seedsFrom: aString)
]

{ #category : '*Rhizome-Discovery' }
RZNode >> servicesOfMember: aGossipEndpoint [
	"What another node offers, as name -> endpoint, or empty while nothing has been
	heard from it. The reading belongs to the discovery, which is also where asking
	the other way round lives - RZDiscovery>>membersOffering:."

	^ self discovery servicesOf: aGossipEndpoint
]

{ #category : '*Rhizome-Discovery' }
RZNode >> startGossiping [
	gossiper start
]

{ #category : '*Rhizome-Discovery' }
RZNode >> stopGossiping [
	gossiper ifNotNil: [ gossiper stop ]
]

{ #category : '*Rhizome-Discovery' }
RZNode >> textFrom: anObject [
	"A single value of a configuration as trimmed text, or nil where there is none:
	absent, null or empty."

	| text |
	anObject ifNil: [ ^ nil ].
	text := anObject asString trimBoth.
	^ text isEmpty
		  ifTrue: [ nil ]
		  ifFalse: [ text ]
]

{ #category : '*Rhizome-Discovery' }
RZNode class >> busyKey [
	"The key a node publishes how busy it is under. Beside #openDatabasesKey and for
	the same reason; a key of its own so that it has its own version."

	^ 'busy'
]

{ #category : '*Rhizome-Discovery' }
RZNode class >> openDatabasesKey [
	"The key a node publishes its open databases under. Beside #servicePrefix and
	for the same reason: what is published is the discovery's vocabulary, and the
	one place that spells it is here rather than in Gossip or in a caller."

	^ 'databases.open'
]

{ #category : '*Rhizome-Discovery' }
RZNode class >> databaseIdFrom: aKey [
	"The id of the database a key under #databasePrefix names."

	^ aKey allButFirst: self databasePrefix size
]

{ #category : '*Rhizome-Discovery' }
RZNode class >> databaseKeyFor: anId [
	"The key one open database is published under, the role it is played in as the
	value."

	^ self databasePrefix , anId
]

{ #category : '*Rhizome-Discovery' }
RZNode class >> databasePrefix [
	"The namespace open databases are published under, one key each, beside
	#servicePrefix and for the same reason. It does not begin #openDatabasesKey:
	'databases.open' differs from it in the ninth character."

	^ 'database.'
]

{ #category : '*Rhizome-Discovery' }
RZNode class >> isServiceKey: aString [
	^ aString beginsWith: self servicePrefix
]

{ #category : '*Rhizome-Discovery' }
RZNode class >> knownServices [
	"The names in use, and the vocabulary is not new: ApptiveGridService>>componentName
	has been answering 'apptive-base' and 'apptive-account' all along, and the internal
	proxy tells components apart by exactly those. 'apptive-scheduler' joins them - it
	was never one of the four kinds a node could be, which is why the scheduler image
	has been announcing itself as a metabase and saying nothing about the scheduler.

	'replication' is Rhizome's own, not an apptive component: it is what serves
	/cluster and /ws. Hence no prefix on it.

	And a node that offers none is a real case, not a gap: Rhizome decisions of
	2026-09-22 named #lurker for a laptop taking part without taking on work, and
	since 2026-09-25 that laptop is a GossipObserver, which publishes nothing. In
	this shape it needs no name of its own - it is the empty set of services.

	Not enforced. A name that is not here travels rather than being refused, the same
	way a wrong type used to."

	^ #( 'apptive-base' 'apptive-account' 'apptive-metabase' 'apptive-scheduler'
	     'replication' )
]

{ #category : '*Rhizome-Discovery' }
RZNode class >> serviceKeyFor: aServiceName [
	^ self servicePrefix , aServiceName
]

{ #category : '*Rhizome-Discovery' }
RZNode class >> serviceNameFrom: aKey [
	^ aKey allButFirst: self servicePrefix size
]

{ #category : '*Rhizome-Discovery' }
RZNode class >> servicePrefix [
	"The namespace services are published under, so that reading them back is a
	convention of the discovery rather than a string comparison scattered about.

	It lives here and not in Gossip: Gossip names Rhizome nowhere and must not - what
	a service is, is not part of a gossip protocol. This sits beside the other things
	the discovery layer puts into a gossip state."

	^ 'service.'
]
