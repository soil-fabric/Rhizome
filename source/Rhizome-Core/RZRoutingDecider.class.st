"
Answers 'where does database X go?' with an RZRoutingDecision. One question, one answer; carrying it out - opening, handing the request on, counting - is the caller's.

In this order:
1. The database is open in this image, as the node asks the one that holds the databases (RZNode>>hasOpenDatabase:, not the gossip list #openDatabases, which lags behind): local, reason #open. Without a node this step is skipped.
2. Otherwise the host ranked first for it over the configured host list. With no host list, or no name for this machine, nothing is placed: local, reason #unplaced.
3. Rank 1 is this machine: the load placement is asked (#endpointServing:onHost:). Nobody clearly lighter beside this image: local, reason #placement. Otherwise forward to that image, reason #load, with its busy value.
4. Rank 1 is another machine: the load placement is asked for an image there. One is known: forward, reason #placement. None is: local, reason #fallback - on a shared disk any image can open the database. With separate disks this is where #retry will come from.

What it is given, and nothing else is read - except that #hostNames, #ownHostName and #ranking, where they were not given, are read from the node (RZNode>>hostNames, #ownHostName, #ranking), which holds them once for every question; a value that was given wins:
- #node, asked #hasOpenDatabase: at every question, or nil;
- #serviceName, the service the images are asked for ('apptive-base');
- #hostNames, the machine list as the deployment wrote it, and #ownHostName, this machine's name in that list;
- #ranking, anything that answers #rankHostNames:forKey: with the names best first (RZRendezvousHashingStrategy does); the decider names no hash and Rhizome-Core stays free of them;
- #loadPlacement, anything that answers #endpointServing:onHost: with 'address:port' -> busy or nil (RZLoadPlacement does), or nil where this image takes no part in a cluster: then there is nobody to hand on to.

The switch for load and the freshness belong to the load placement, not here. Built at every question, as ApptiveGridNode builds a load placement, a changed switch counts at once; held across questions, it is as frozen as the load placement it holds. Rank 1 is compared with #ownHostName; RZLoadPlacement recognises this machine by the endpoint this image published - the two agree where APPTIVE_ENDPOINT and the host list name the machine alike.
"
Class {
	#name : 'RZRoutingDecider',
	#superclass : 'Object',
	#instVars : [
		'node',
		'serviceName',
		'hostNames',
		'ownHostName',
		'ranking',
		'loadPlacement'
	],
	#category : 'Rhizome-Core',
	#package : 'Rhizome-Core'
}

{ #category : 'deciding' }
RZRoutingDecider >> decisionFor: aDatabaseId [
	"see the class comment for the order of the questions"

	| rankOne chosen hosts ownHost |
	(node notNil and: [ node hasOpenDatabase: aDatabaseId ]) ifTrue: [
		^ RZRoutingDecision local reason: #open; yourself ].
	hosts := self effectiveHostNames.
	ownHost := self effectiveOwnHostName.
	(hosts isNil or: [ hosts isEmpty or: [ ownHost isNil ] ]) ifTrue: [
		^ RZRoutingDecision local reason: #unplaced; yourself ].
	rankOne := (self effectiveRanking rankHostNames: hosts forKey: aDatabaseId) first.
	chosen := loadPlacement ifNotNil: [ :each |
		each endpointServing: serviceName onHost: rankOne ].
	rankOne = ownHost ifTrue: [
		^ chosen
			ifNil: [
				RZRoutingDecision local
					reason: #placement;
					rankOneHost: rankOne;
					yourself ]
			ifNotNil: [
				(RZRoutingDecision forward: chosen key)
					reason: #load;
					rankOneHost: rankOne;
					busy: chosen value;
					yourself ] ].
	^ chosen
		ifNil: [
			RZRoutingDecision local
				reason: #fallback;
				rankOneHost: rankOne;
				yourself ]
		ifNotNil: [
			(RZRoutingDecision forward: chosen key)
				reason: #placement;
				rankOneHost: rankOne;
				busy: chosen value;
				yourself ]
]

{ #category : 'private' }
RZRoutingDecider >> effectiveHostNames [
	"What was handed in, else what the node was set to."

	^ hostNames ifNil: [ node ifNotNil: [ :each | each hostNames ] ]
]

{ #category : 'private' }
RZRoutingDecider >> effectiveOwnHostName [
	^ ownHostName ifNil: [ node ifNotNil: [ :each | each ownHostName ] ]
]

{ #category : 'private' }
RZRoutingDecider >> effectiveRanking [
	^ ranking ifNil: [ node ifNotNil: [ :each | each ranking ] ]
]

{ #category : 'accessing' }
RZRoutingDecider >> hostNames [
	^ hostNames
]

{ #category : 'accessing' }
RZRoutingDecider >> hostNames: aCollection [
	hostNames := aCollection
]

{ #category : 'accessing' }
RZRoutingDecider >> loadPlacement [
	^ loadPlacement
]

{ #category : 'accessing' }
RZRoutingDecider >> loadPlacement: anObject [
	"Anything that answers #endpointServing:onHost:, or nil."

	loadPlacement := anObject
]

{ #category : 'accessing' }
RZRoutingDecider >> node [
	^ node
]

{ #category : 'accessing' }
RZRoutingDecider >> node: anRZNode [
	node := anRZNode
]

{ #category : 'accessing' }
RZRoutingDecider >> ownHostName [
	^ ownHostName
]

{ #category : 'accessing' }
RZRoutingDecider >> ownHostName: aString [
	ownHostName := aString
]

{ #category : 'accessing' }
RZRoutingDecider >> ranker: anObject [
	"Forwards to #ranking:. apptive-common (ApptiveGridNode>>routingDecisionFor:) still calls this; it goes once that is changed to #ranking:."

	self ranking: anObject
]

{ #category : 'accessing' }
RZRoutingDecider >> ranking [
	^ ranking
]

{ #category : 'accessing' }
RZRoutingDecider >> ranking: anObject [
	"Anything that answers #rankHostNames:forKey:, best first."

	ranking := anObject
]

{ #category : 'accessing' }
RZRoutingDecider >> serviceName [
	^ serviceName
]

{ #category : 'accessing' }
RZRoutingDecider >> serviceName: aString [
	serviceName := aString
]
