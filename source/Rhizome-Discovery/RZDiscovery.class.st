"
What this image knows about the other images: their gossip endpoints, and nothing more.

It sits on top of Rhizome-Core, the model, and adds the one outside dependency it needs: Gossip. That is the whole point of the package cut - an Apptive image can take the model and discovery without taking Soil, Zinc or murmur3 along, because those live in packages of their own.

It makes no statement about liveness. A member appearing here means it has been heard from, not that it is up - deciding ""gone"" waits for a failure detector of its own.
"
Class {
	#name : 'RZDiscovery',
	#superclass : 'Object',
	#instVars : [
		'gossiper'
	],
	#category : 'Rhizome-Discovery',
	#package : 'Rhizome-Discovery'
}

{ #category : 'accessing' }
RZDiscovery class >> busyUnknown [
	"What a member that has said nothing counts as: the middle of 0 to 10, so that
	it is neither preferred nor avoided. Every image that does not publish a value
	yet is one, and so is every member not heard from."

	^ 5
]

{ #category : 'instance creation' }
RZDiscovery class >> hostAndPortFrom: aString [
	"A published service endpoint, split the way a caller needs it: 'host' -> port.
	The same shape #seedFrom: parses, and for the same reason - a deployment writes
	an address and a port on one line, and exactly one place here knows that."

	| parts |
	parts := $: split: aString trimBoth.
	^ parts first trimBoth -> parts second trimBoth asInteger
]

{ #category : 'instance creation' }
RZDiscovery class >> on: aGossiper [
	^ self new
		gossiper: aGossiper;
		yourself
]

{ #category : 'instance creation' }
RZDiscovery class >> seedFrom: aString [
	"One seed, written the way a deployment writes it: an address, optionally with a
	port - '10.10.1.2' or '10.10.1.2:1999'. Without a port the gossip default is
	used, so the common case stays short."

	| parts |
	parts := $: split: aString trimBoth.
	^ GossipEndpoint
		  address: (NetNameResolver addressForName: parts first trimBoth)
		  port: (parts size > 1
			   ifTrue: [ parts second trimBoth asInteger ]
			   ifFalse: [ GossipServer new defaultPort ])
]

{ #category : 'instance creation' }
RZDiscovery class >> seedsFrom: aString [
	"A whole seed list on one line, addresses separated by commas -
	'10.10.1.2, 10.10.1.3:1999'. One entry is #seedFrom:.

	A deployment that can hand over a list hands over a list and uses that one per
	entry; this is for the places where there is only a line to write in.

	It replaces APPTIVE_PROXIES, which named the proxies every component had to go
	through; a seed is only where gossip starts asking, and the list stops being the
	membership as soon as more than the seeds are known."

	^ (($, split: aString) collect: [ :each | each trimBoth ])
		  reject: [ :each | each isEmpty ]
		  thenCollect: [ :each | self seedFrom: each ]
]

{ #category : 'accessing' }
RZDiscovery >> busyOf: aGossipEndpoint [
	"How busy that member says it is, a whole number from 0 to 10; #busyUnknown for
	a member that has said nothing - never heard from, or an image that does not
	publish it yet. Whoever needs to tell those apart asks #busyOf:ifAbsent:."

	^ self busyOf: aGossipEndpoint ifAbsent: [ self class busyUnknown ]
]

{ #category : 'accessing' }
RZDiscovery >> busyOf: aGossipEndpoint ifAbsent: aBlock [
	^ gossiper
		  valueOfKey: RZNode busyKey
		  atMember: aGossipEndpoint
		  ifAbsent: aBlock
]

{ #category : 'accessing' }
RZDiscovery >> candidatesByLoadServing: aServiceName onHost: aHostName within: aDuration [
	"The same members as #candidatesServing:onHost:within:, least busy first."

	^ (self candidatesByLoadServing: aServiceName within: aDuration)
		  select: [ :each | (self hostOfEndpoint: each key) = aHostName ]
]

{ #category : 'accessing' }
RZDiscovery >> candidatesByLoadServing: aServiceName within: aDuration [
	"Where the members that serve that service can be reached, whichever machine
	they are on, each with how busy it says it is: 'address:port' -> 0 to 10, as an
	array with the least busy first. Equally busy ones are ordered by endpoint, so
	that the answer is the same every time it is asked. Only members heard of within
	that time count; see #membersOffering:within:. Empty while nothing qualifies."

	^ ((self membersOffering: aServiceName within: aDuration) collect: [ :each |
		   (self endpointOfService: aServiceName on: each) -> (self busyOf: each) ])
		  sort: [ :a :b |
			  a value = b value
				  ifTrue: [ a key <= b key ]
				  ifFalse: [ a value < b value ] ]
]

{ #category : 'accessing' }
RZDiscovery >> candidatesServing: aServiceName onHost: aHostName within: aDuration [
	"Where the members that serve that service on that machine can be reached, each
	with how busy that member says it is: an array of 'address:port' -> 0 to 10, a
	member without a value at #busyUnknown. The machine is told apart by the host
	part of the endpoint the member published for the service; a member is not asked
	which machine it is on.

	Only members heard of within that time count. Without a failure detector a
	member that is gone stays in the table for good, and the time since #lastSeen: is
	what keeps it out. Empty while nothing qualifies - also during the first seconds
	of an image's life."

	^ (self candidatesByLoadServing: aServiceName within: aDuration)
		  select: [ :each | (self hostOfEndpoint: each key) = aHostName ]
]

{ #category : 'accessing' }
RZDiscovery >> endpointOfService: aServiceName on: aGossipEndpoint [
	"Where that member serves that service - 'address:port' as it published it - or
	nil when it does not, or when nothing has been heard from it at all.

	This is not the gossip endpoint and must not be confused with it. What gossip
	publishes is where gossip is reachable; where a service answers is a value like
	any other, and the two coincide only if a deployment makes them."

	^ (self servicesOf: aGossipEndpoint) at: aServiceName ifAbsent: [ nil ]
]

{ #category : 'accessing' }
RZDiscovery >> endpointsWithDatabaseOpen: anId serving: aServiceName within: aDuration [
	"Where the members that say they hold that database open can be reached for
	that service: 'address:port', the one playing primary first, then the others,
	each group least busy first. Only members that serve the service and were heard
	of within that time. Gossip's list lags behind what is open, so this is a hint
	for a caller from outside; an image's own decision does not read it."

	| ranked |
	ranked := ((self membersOffering: aServiceName within: aDuration) select: [ :each |
		           (self holdsDatabase: anId on: each) ]) collect: [ :each |
		          | primary |
		          primary := (self roleOf: anId on: each) = RZNode primaryRole.
		          { primary ifTrue: [ 0 ] ifFalse: [ 1 ]. self busyOf: each.
		          (self endpointOfService: aServiceName on: each) } ].
	^ (ranked sort: [ :a :b |
		   a first = b first
			   ifFalse: [ a first < b first ]
			   ifTrue: [
				   (a at: 2) = (b at: 2)
					   ifTrue: [ (a at: 3) <= (b at: 3) ]
					   ifFalse: [ (a at: 2) < (b at: 2) ] ] ]) collect: #third
]

{ #category : 'accessing' }
RZDiscovery >> membersWithDatabaseOpen: anId [
	"Every member that says it holds that database open, the local one included, in
	whatever role. Which role each of them plays is #roleOf:on:.

	A hint, and deliberately not more. Where a database *belongs* is not answered
	here - rendezvous hashing ranks the hosts, and the rank is what decides.

	*Several answers are normal, and they do not say who may write.* In replication
	mode a database is open on several images and full - primary - on exactly one;
	the others hold a replica. Two of them calling themselves primary is the thing
	worth seeing, and seeing it means asking #roleOf:on: for each, not counting the
	members here."

	^ self members select: [ :each | self holdsDatabase: anId on: each ]
]

{ #category : 'accessing' }
RZDiscovery >> openDatabasesOf: aGossipEndpoint [
	"Which databases that member holds open and in which role, as id -> role. Empty
	while nothing has been heard from it - and empty is also the honest answer for a
	member that holds none.

	A member says it in one of three forms, and this reads all of them, because it
	does not know which protocol the other speaks and should not have to:
	- one key per database under #databasePrefix, the role as the value: what a
	  member whose gossiper can delete a key writes;
	- one map under #openDatabasesKey, id -> role: what the others write;
	- a plain list of ids under the same key, from before the role came later. It is
	  read as ids with no role rather than being refused: during a rollout both are
	  on the air at once, and a reader that breaks on the older form would break on
	  exactly the members that have not been restarted yet.
	A member writes only one of them. Where a member has more than one, a key wins
	over the map for the database it names.

	Reads every key of the member under the prefix. What is asked per call between
	the services is #roleOf:on: and #holdsDatabase:on:, which ask for the one key."

	| opened |
	opened := (self publishedMapOf: aGossipEndpoint) copy.
	(gossiper
		 valuesWithKeyPrefix: RZNode databasePrefix
		 atMember: aGossipEndpoint) keysAndValuesDo: [ :key :role |
		opened at: (RZNode databaseIdFrom: key) put: role ].
	^ opened
]

{ #category : 'accessing' }
RZDiscovery >> publishedMapOf: aGossipEndpoint [
	"What the member put under #openDatabasesKey as id -> role, the older list read
	as ids with no role, and empty where there is nothing."

	| published |
	published := gossiper
		             valueOfKey: RZNode openDatabasesKey
		             atMember: aGossipEndpoint
		             ifAbsent: [ ^ Dictionary new ].
	published isDictionary ifTrue: [ ^ published ].
	^ (published collect: [ :each | each -> nil ]) asDictionary
]

{ #category : 'accessing' }
RZDiscovery >> roleOf: anId on: aGossipEndpoint [
	"The role that member says it is playing for that database, or nil when it does
	not hold it open - and also nil when it holds it but published no role, which is
	what an image from before the role looks like.

	Read against RZRendezvousHashingStrategy>>hostNamesForKey: this is the
	interesting answer: a member acting as primary for a database it is only ranked
	second for has taken over, and that is not something any rank can tell you.

	Asks the one key first and the map only then, so that it does not go through
	every key of the member: it runs on every call between the services."

	^ gossiper
		  valueOfKey: (RZNode databaseKeyFor: anId)
		  atMember: aGossipEndpoint
		  ifAbsent: [ (self publishedMapOf: aGossipEndpoint) at: anId ifAbsent: [ nil ] ]
]

{ #category : 'accessing' }
RZDiscovery >> gossiper [
	^ gossiper
]

{ #category : 'accessing' }
RZDiscovery >> gossiper: aGossiper [
	gossiper := aGossiper
]

{ #category : 'accessing' }
RZDiscovery >> hostOfEndpoint: aString [
	"The machine part of a published 'host:port', or of a bare host."

	^ ($: split: aString) first trimBoth
]

{ #category : 'accessing' }
RZDiscovery >> hostsOfService: aServiceName within: aDuration [
	"The machines that serve that service, by the host part of the endpoints the
	members published for it, each once, ordered by name. Only members heard of
	within that time; see #membersOffering:within:."

	^ ((self membersOffering: aServiceName within: aDuration) collect: [ :each |
		   self hostOfEndpoint: (self endpointOfService: aServiceName on: each) ])
		  asSet asArray sort
]

{ #category : 'testing' }
RZDiscovery >> holdsDatabase: anId on: aGossipEndpoint [
	"Whether that member says it holds that database open, in whatever role, in any
	of the three forms of #openDatabasesOf:. Asks the one key first, then the map;
	see #roleOf:on:."

	gossiper
		valueOfKey: (RZNode databaseKeyFor: anId)
		atMember: aGossipEndpoint
		ifAbsent: [ ^ (self publishedMapOf: aGossipEndpoint) includesKey: anId ].
	^ true
]

{ #category : 'testing' }
RZDiscovery >> includesMember: aGossipEndpoint [
	^ gossiper knowsMember: aGossipEndpoint
]

{ #category : 'accessing' }
RZDiscovery >> lastSeen: aGossipEndpoint [
	"When this image last saw that member's own heartbeat move forward, or nil
	while nothing has ever been heard from it. That difference is the point: it
	separates 'never heard of' from 'heard of long ago'.

	Handed out without judgement. Whether a member is gone is not decided here -
	that waits until there is a failure detector of its own
	(Entscheidung 4, Rhizome decisions of 2026-09-22).

	A heartbeat relayed through a neighbour counts as well. Until Gossip 59eb796 it
	did not: a copy's version stood still, so a third party's heartbeat was relayed
	once, on first contact, and for a member this image did not talk to directly the
	timestamp stopped there. That limit was measured on 2026-09-22 and found again
	by the observer on 2026-09-25, which talks to one node only.

	So liveness travels, and the timestamp says 'somebody in this cluster heard from
	it, and I have been told' rather than 'I heard from it'.

	*What follows for a failure detector,* and it is the difference between two
	questions: 'can I reach it' is not answered here and never was. While a member
	is cut off from this image alone, its timestamp keeps moving, because the others
	still hear it - which is right, and is why a detector must not read this as
	reachability. And while a member is cut off from everyone, the timestamp may
	still move once more, when a third party delivers a heartbeat this image had not
	caught up on yet; after that it stands still."
	^ gossiper lastSeenOfMember: aGossipEndpoint
]

{ #category : 'accessing' }
RZDiscovery >> localMember [
	^ gossiper localEndpoint
]

{ #category : 'accessing' }
RZDiscovery >> members [
	"Every endpoint this image has heard of, its own included."
	^ gossiper memberEndpoints
]

{ #category : 'accessing' }
RZDiscovery >> membersOffering: aServiceName [
	"Every member that says it serves that, the local one included. Empty while
	nothing offering it has been heard of - an answer a caller has to be able to live
	with, because it is also the answer during the first seconds of an image's life.

	Says nothing about liveness, like everything here: a member listed has been heard
	from, not that it is up. Whoever needs that asks #lastSeen:.

	The order is whatever the endpoint table happens to hand out. Choosing among
	several is the caller's business, and no answer here is a load balancer."

	^ self members select: [ :each |
		  (self endpointOfService: aServiceName on: each) notNil ]
]

{ #category : 'accessing' }
RZDiscovery >> membersOffering: aServiceName within: aDuration [
	"The members of #membersOffering: that were heard of within that time, as an
	array. Without a failure detector a member that is gone stays in the table for
	good, and the time since #lastSeen: is what keeps it out."

	| now |
	now := gossiper clock now.
	^ (self membersOffering: aServiceName) asArray select: [ :each |
		  (self lastSeen: each)
			  ifNil: [ false ]
			  ifNotNil: [ :seen | now - seen <= aDuration ] ]
]

{ #category : 'accessing' }
RZDiscovery >> servicesOf: aGossipEndpoint [
	"What that member says it offers, as name -> endpoint. Empty when nothing has
	been heard from it, and empty when it serves nothing - a node may take part and
	offer none.

	Read by the namespace rather than by a fixed set of keys: which services exist is
	not something this has to know, and a name nobody here recognises still arrives."

	| services |
	services := Dictionary new.
	(gossiper
		 valuesWithKeyPrefix: RZNode servicePrefix
		 atMember: aGossipEndpoint) keysAndValuesDo: [ :key :value |
		services at: (RZNode serviceNameFrom: key) put: value ].
	^ services
]

{ #category : 'accessing' }
RZDiscovery >> size [
	^ self members size
]
