"
The rule by which an image decides where a request for a database goes: answers 'where does database X go?' with an RZRoutingDecision. One question, one answer; carrying it out - opening, handing the request on, counting - is the caller's.

In this order:
1. The database is open in this image, as the node asks the one that holds the databases (RZNode>>hasOpenDatabase:, not the gossip list #openDatabases, which lags behind): local, reason #open. Without a node this step is skipped.
2. Otherwise the configured host list is ranked for it. With no host list, or no name for this machine, nothing is placed: local, reason #unplaced.
3. The first #ranksTried machines are asked in rank order, so that a database whose machine is gone is taken by the next one by every image alike:
- this machine: the load placement is asked for an image beside this one. Nobody clearly lighter: local, reason #placement at rank 1, #fallback further down. Otherwise forward to that image, reason #load, with its busy value.
- another machine: the load placement is asked for an image there. One is known: forward, reason #placement. None is: the next machine.
4. None of them had an image: local, reason #fallback - on a shared disk any image can open the database. With separate disks this is where #retry will come from.

#decisionFor:excluding: asks the same with endpoints that are out of the question, which is how a caller goes on after one took no connection. The decision names the #rank it settled on.

#betterHomeFor:excluding: is the other way round, for a database this image holds: is there a machine ranked before this one that has an image to take it? Whether it is open here is not asked - that it is is why the question is put. Handing it over is the caller's.

What it is given, and nothing else is read - except that #hostNames, #ownHostName and #ranking, where they were not given, are read from the node (RZNode>>hostNames, #ownHostName, #ranking), which holds them once for every question; a value that was given wins:
- #node, asked #hasOpenDatabase: at every question, or nil;
- #serviceName, the service the images are asked for ('apptive-base');
- #hostNames, the machine list as the deployment wrote it, and #ownHostName, this machine's name in that list;
- #ranking, anything that answers #rankHostNames:forKey: with the names best first (RZRendezvousHashingStrategy does); routing names no hash and Rhizome-Core stays free of them;
- #loadPlacement, anything that answers #endpointServing:onHost:excluding: with 'address:port' -> busy or nil (RZLoadPlacement does), or nil where this image takes no part in a cluster: then there is nobody to hand on to;
- #pool, the pool the database belongs to, or nil where it names none.

With a #pool only the images of that pool are candidates (the load placement is then asked #endpointServing:onHost:inPool:excluding:), and this image may open the database only if it serves that pool itself (RZNode>>pool). The ranking stays the one over all machines: a machine without an image of the pool is passed over like one without any image, and since the machines of a pool may be few among many, all of them are asked and not only the first #ranksTried. An image of another pool never opens the database: where it would have been local, it hands on to an image of the pool on its own machine or goes on down the ranking, and where nobody is left the answer is #retry, reason #pool.

The switch for load and the freshness belong to the load placement, not here. Built at every question, as ApptiveGridNode builds a load placement, a changed switch counts at once; held across questions, it is as frozen as the load placement it holds. A ranked machine is compared with #ownHostName; RZLoadPlacement recognises this machine by the endpoint this image published - the two agree where APPTIVE_ENDPOINT and the host list name the machine alike.
"
Class {
	#name : 'RZRouting',
	#superclass : 'Object',
	#instVars : [
		'node',
		'serviceName',
		'hostNames',
		'ownHostName',
		'ranking',
		'loadPlacement',
		'pool'
	],
	#category : 'Rhizome-Core',
	#package : 'Rhizome-Core'
}

{ #category : 'deciding' }
RZRouting >> betterHomeFor: aDatabaseId excluding: anEndpointCollection [
	"Where a database open in this image would be better off: a forward to an image on
	a machine ranked before this one, the first of the ranking that has one, or nil
	where it may stay. A machine that is not in the first #ranksTried counts as
	behind all of them. An endpoint in anEndpointCollection is no home."

	| hosts ownHost ranked ownRank |
	loadPlacement ifNil: [ ^ nil ].
	hosts := self effectiveHostNames.
	ownHost := self effectiveOwnHostName.
	(hosts isNil or: [ hosts isEmpty or: [ ownHost isNil ] ]) ifTrue: [ ^ nil ].
	ranked := (self effectiveRanking rankHostNames: hosts forKey: aDatabaseId) asArray.
	ownRank := ranked indexOf: ownHost ifAbsent: [ ranked size + 1 ].
	1 to: ((self ranksAskedOf: ranked) min: ownRank - 1) do: [ :rank |
		(self candidateOnHost: (ranked at: rank) excluding: anEndpointCollection)
			ifNotNil: [ :chosen |
			^ (RZRoutingDecision forward: chosen key)
				  reason: #placement;
				  rankOneHost: ranked first;
				  rank: rank;
				  busy: chosen value;
				  yourself ] ].
	^ nil
]


{ #category : 'private' }
RZRouting >> candidateOnHost: aHostName excluding: anEndpointCollection [
	"The image the load placement chooses on that machine, among those of #pool
	where there is one; nil where it chooses none or there is nobody to ask."

	loadPlacement ifNil: [ ^ nil ].
	^ pool
		  ifNil: [
			  loadPlacement
				  endpointServing: serviceName
				  onHost: aHostName
				  excluding: anEndpointCollection ]
		  ifNotNil: [
			  loadPlacement
				  endpointServing: serviceName
				  onHost: aHostName
				  inPool: pool
				  excluding: anEndpointCollection ]
]

{ #category : 'deciding' }
RZRouting >> decisionFor: aDatabaseId [
	^ self decisionFor: aDatabaseId excluding: #(  )
]

{ #category : 'deciding' }
RZRouting >> decisionFor: aDatabaseId excluding: anEndpointCollection [
	"see the class comment for the order of the questions"

	| hosts ownHost ranked |
	(node notNil and: [ node hasOpenDatabase: aDatabaseId ]) ifTrue: [
		^ RZRoutingDecision local reason: #open; yourself ].
	hosts := self effectiveHostNames.
	ownHost := self effectiveOwnHostName.
	(hosts isNil or: [ hosts isEmpty or: [ ownHost isNil ] ]) ifTrue: [
		^ self servesPool
			  ifTrue: [ RZRoutingDecision local reason: #unplaced; yourself ]
			  ifFalse: [ RZRoutingDecision retry reason: #pool; yourself ] ].
	ranked := self effectiveRanking rankHostNames: hosts forKey: aDatabaseId.
	1 to: (self ranksAskedOf: ranked) do: [ :rank |
		| host chosen |
		host := ranked at: rank.
		chosen := self candidateOnHost: host excluding: anEndpointCollection.
		(host = ownHost and: [ self servesPool ]) ifTrue: [
			^ (self decisionOnOwnHost: chosen rank: rank)
				rankOneHost: ranked first;
				yourself ].
		chosen ifNotNil: [
			^ (RZRoutingDecision forward: chosen key)
				reason: #placement;
				rankOneHost: ranked first;
				rank: rank;
				busy: chosen value;
				yourself ] ].
	^ self servesPool
		  ifTrue: [
			  RZRoutingDecision local
				  reason: #fallback;
				  rankOneHost: ranked first;
				  yourself ]
		  ifFalse: [
			  RZRoutingDecision retry
				  reason: #pool;
				  rankOneHost: ranked first;
				  yourself ]
]

{ #category : 'private' }
RZRouting >> decisionOnOwnHost: aCandidateOrNil rank: anInteger [
	"This machine's turn: a clearly lighter image beside this one, else here."

	^ aCandidateOrNil
		ifNil: [
			RZRoutingDecision local
				reason: (anInteger = 1
						 ifTrue: [ #placement ]
						 ifFalse: [ #fallback ]);
				rank: anInteger;
				yourself ]
		ifNotNil: [
			(RZRoutingDecision forward: aCandidateOrNil key)
				reason: #load;
				rank: anInteger;
				busy: aCandidateOrNil value;
				yourself ]
]

{ #category : 'private' }
RZRouting >> effectiveHostNames [
	"What was handed in, else what the node was set to."

	^ hostNames ifNil: [ node ifNotNil: [ :each | each hostNames ] ]
]

{ #category : 'private' }
RZRouting >> effectiveOwnHostName [
	^ ownHostName ifNil: [ node ifNotNil: [ :each | each ownHostName ] ]
]

{ #category : 'private' }
RZRouting >> effectiveRanking [
	^ ranking ifNil: [ node ifNotNil: [ :each | each ranking ] ]
]

{ #category : 'accessing' }
RZRouting >> hostNames [
	^ hostNames
]

{ #category : 'accessing' }
RZRouting >> hostNames: aCollection [
	hostNames := aCollection
]

{ #category : 'accessing' }
RZRouting >> loadPlacement [
	^ loadPlacement
]

{ #category : 'accessing' }
RZRouting >> loadPlacement: anObject [
	"Anything that answers #endpointServing:onHost:, or nil."

	loadPlacement := anObject
]

{ #category : 'accessing' }
RZRouting >> node [
	^ node
]

{ #category : 'accessing' }
RZRouting >> node: anRZNode [
	node := anRZNode
]

{ #category : 'accessing' }
RZRouting >> ownHostName [
	^ ownHostName
]

{ #category : 'accessing' }
RZRouting >> ownHostName: aString [
	ownHostName := aString
]

{ #category : 'accessing' }
RZRouting >> pool [
	^ pool
]

{ #category : 'accessing' }
RZRouting >> pool: aString [
	"The pool the database asked about belongs to, or nil where it names none."

	pool := aString
]

{ #category : 'accessing' }
RZRouting >> ranking [
	^ ranking
]

{ #category : 'accessing' }
RZRouting >> ranking: anObject [
	"Anything that answers #rankHostNames:forKey:, best first."

	ranking := anObject
]

{ #category : 'private' }
RZRouting >> ranksAskedOf: aRankedCollection [
	"How many machines of that ranking are asked: the first #ranksTried, and all of
	them where the database has a pool, whose machines may be anywhere in it."

	^ pool
		  ifNil: [ self ranksTried min: aRankedCollection size ]
		  ifNotNil: [ aRankedCollection size ]
]

{ #category : 'accessing' }
RZRouting >> ranksTried [
	"How many machines of the ranking are asked for an image before the database is
	opened here: the primary, the secondary and the tertiary."

	^ 3
]

{ #category : 'testing' }
RZRouting >> servesPool [
	"Whether this image may open the database: its own pool is the database's. Nil
	is a pool like any other, the one of everything that names none."

	^ (node ifNotNil: [ :each | each pool ]) = pool
]

{ #category : 'accessing' }
RZRouting >> serviceName [
	^ serviceName
]

{ #category : 'accessing' }
RZRouting >> serviceName: aString [
	serviceName := aString
]
