Class {
	#name : 'RZNode',
	#superclass : 'Object',
	#instVars : [
		'port',
		'host',
		'services',
		'openDatabases',
		'databaseKeeper',
		'gossiper',
		'hosts',
		'ownHostName',
		'ranking',
		'freshness'
	],
	#category : 'Rhizome-Core-Objects',
	#package : 'Rhizome-Core',
	#tag : 'Objects'
}

{ #category : 'defaults' }
RZNode class >> defaultFreshness [
	"How recently a member must have been heard from to be offered as a target. The
	same thirty seconds RZLoadPlacement has always used: with no failure detector,
	the time since #lastSeen: is what keeps a member that is gone out of an answer."

	^ 30 seconds
]

{ #category : 'accessing' }
RZNode class >> port: anInteger [ 
	^ self new 
		port: anInteger 
]

{ #category : 'roles' }
RZNode class >> primaryRole [
	"The role of the host ranked first for a database."

	^ #primary
]

{ #category : 'roles' }
RZNode class >> roleAtRank: anInteger [
	"The role a host has for a database by its rank - 1 primary, 2 secondary, 3
	tertiary - and nil beyond. Ranks are what rendezvous hashing gives; whether a
	host actually plays the role is what #openDatabases says."

	anInteger = 1 ifTrue: [ ^ self primaryRole ].
	anInteger = 2 ifTrue: [ ^ self secondaryRole ].
	anInteger = 3 ifTrue: [ ^ self tertiaryRole ].
	^ nil
]

{ #category : 'roles' }
RZNode class >> secondaryRole [
	^ #secondary
]

{ #category : 'roles' }
RZNode class >> tertiaryRole [
	^ #tertiary
]

{ #category : 'accessing' }
RZNode >> address [
	^ host address
]

{ #category : 'public - layout' }
RZNode >> cluster [
	^ host cluster 
]

{ #category : 'accessing' }
RZNode >> databaseKeeper [
	^ databaseKeeper
]

{ #category : 'accessing' }
RZNode >> databaseKeeper: anObject [
	"Whatever manages the databases of this image and answers #hasOpenDatabase:,
	or nil. The node manages none itself; it is handed the one that does."

	databaseKeeper := anObject
]

{ #category : 'accessing' }
RZNode >> freshness [
	"How recently a member must have been heard from to count in the answers of
	this node, unless a question names its own. Set once, not asked per question."

	^ freshness ifNil: [ self class defaultFreshness ]
]

{ #category : 'accessing' }
RZNode >> freshness: aDuration [
	freshness := aDuration
]

{ #category : 'as yet unclassified' }
RZNode >> handlesKey: aString [ 
	^ (host resolveHostForKey: aString) == host
		and: [ (host resolveNodeForKey: aString) == self ]
]

{ #category : 'testing' }
RZNode >> hasOpenDatabase: aDatabaseId [
	"Asked of the one that really holds the databases, not of #openDatabases: that
	is what is published through gossip, entered after a database was opened, and
	so it lags behind. A decision about this image is taken where the databases
	are. Without a keeper nothing is known to be open."

	^ databaseKeeper
		  ifNil: [ false ]
		  ifNotNil: [ :keeper | keeper hasOpenDatabase: aDatabaseId ]
]

{ #category : 'accessing' }
RZNode >> host [
	^ host
]

{ #category : 'accessing' }
RZNode >> host: aRZHost [ 
	host := aRZHost 
]

{ #category : 'accessing' }
RZNode >> hostNames [
	"The names of all machines of the deployment, as it wrote them, whatever their
	pool; see #hosts. Empty while none is set, which places nothing."

	^ self hosts collect: [ :each | each name ]
]

{ #category : 'accessing' }
RZNode >> hostNames: aCollectionOfNames [
	"Machines that name no pool."

	self hosts: aCollectionOfNames
]

{ #category : 'accessing' }
RZNode >> hostNamesInPool: aPoolName [
	"The machines of that pool, in the order of the host list: the list rendezvous
	hashing ranks for a database of that pool. Nil is the pool of the machines that
	name none."

	^ (self hosts select: [ :each | each pool = aPoolName ]) collect: [ :each |
		  each name ]
]

{ #category : 'accessing' }
RZNode >> hosts [
	"The machines of the deployment, all of them, each an RZHostDescription with its
	name and its pool. Set once - from the configuration section, see
	#configureFrom: - and not handed in with every question. Empty while none is
	set."

	^ hosts ifNil: [ #(  ) ]
]

{ #category : 'accessing' }
RZNode >> hosts: aCollection [
	"Descriptions, or what RZHostDescription class>>from: reads as one."

	hosts := (aCollection collect: [ :each | RZHostDescription from: each ]) asArray
]

{ #category : 'testing' }
RZNode >> isLocalHost [
	^ host isLocal
]

{ #category : 'testing' }
RZNode >> isLocalNode [
	self subclassResponsibility 
]

{ #category : 'accessing' }
RZNode >> openDatabases [
	"Which databases this node holds open and in which role, as it last said, as
	id -> role. Kept here for the same reason #services is: what a node is and does
	belongs to the node, and what gossip makes of it belongs to the discovery."

	^ openDatabases ifNil: [ openDatabases := Dictionary new ]
]

{ #category : 'accessing' }
RZNode >> openDatabases: aDictionaryOfIdsAndRoles [
	openDatabases := aDictionaryOfIdsAndRoles
]

{ #category : 'accessing' }
RZNode >> ownHostName [
	"This machine's name in #hostNames: the one set for it, else the name of the host
	this node sits on, else nil - a node that knows neither places nothing."

	^ ownHostName ifNil: [ host ifNotNil: [ host name ] ]
]

{ #category : 'accessing' }
RZNode >> ownHostName: aString [
	ownHostName := aString
]

{ #category : 'accessing' }
RZNode >> pool [
	"The pool of the machine this node is on, as the host list says, and so the pool
	of this node: a machine is in one pool and its images with it. Nil where the
	machine names none or is not in the list."

	^ self hosts
		  detect: [ :each | each name = self ownHostName ]
		  ifFound: [ :each | each pool ]
		  ifNone: [ nil ]
]

{ #category : 'accessing' }
RZNode >> port [
	^ port
]

{ #category : 'accessing' }
RZNode >> port: anInteger [ 
	port := anInteger
]

{ #category : 'placement' }
RZNode >> primaryHostForKey: aString [
	"The host ranked first for that key over #hostNames, or nil while there is no
	host list. From memory, like everything here: nothing is asked of the network."

	^ (self rankedHostsForKey: aString) ifEmpty: [ nil ] ifNotEmpty: [ :ranked | ranked first ]
]

{ #category : 'printing' }
RZNode >> printOn: aStream [ 
	aStream << 'port: ' << port asString.
	aStream << ', '.
	host printOn: aStream
]

{ #category : 'placement' }
RZNode >> rankedHostsForKey: aString [
	"All hosts of #hostNames in the order the ranking gives them for that key, best
	first: the primary host, then the ones behind it. Empty while there is no host
	list."

	^ self hostNames
		ifEmpty: [ #(  ) ]
		ifNotEmpty: [ :names | self ranking rankHostNames: names forKey: aString ]
]

{ #category : 'accessing' }
RZNode >> ranking [
	"Whatever ranks host names for a key - anything that answers
	#rankHostNames:forKey:, best first. Rendezvous hashing unless another was set;
	which one that is, is #defaultRanking, and it lives in Rhizome-Placement because
	Rhizome-Core names no hash."

	^ ranking ifNil: [ ranking := self defaultRanking ]
]

{ #category : 'accessing' }
RZNode >> ranking: anObject [
	ranking := anObject
]

{ #category : 'as yet unclassified' }
RZNode >> targetNodeFor: aString [ 
	^ (self handlesKey: aString)
		ifTrue: [ self ]
		ifFalse: [ (host resolveHostForKey: aString) resolveNodeForKey: aString  ] 
]

{ #category : 'accessing' }
RZNode >> offers: aServiceName at: anEndpoint [
	"This node serves that, and it is reachable there. One endpoint per service, so
	two services of one node may share an address or not - whether they do is a
	question for the deployment and not for the protocol.

	The name is the name the rest of the system already uses for a component -
	'apptive-base', 'apptive-account' - plus what Rhizome serves itself."

	self services at: aServiceName put: anEndpoint
]

{ #category : 'accessing' }
RZNode >> services [
	"What this node offers, as name -> endpoint. Empty is a real answer: a node that
	serves nothing still takes part, hears everybody and is heard."

	^ services ifNil: [ services := Dictionary new ]
]
