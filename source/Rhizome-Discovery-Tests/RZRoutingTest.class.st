"
Where a database goes, one test for each line of the decision. The ranking is scripted (RZScriptedRanking), so no hash is involved, and the load placement is a real one over a gossiper filled by hand, with a scripted random; what RZLoadPlacementTest already checks - which image is chosen - is not checked again here, only that the decision carries what was chosen.

This image is node1:3601. The databases are 'db-1', ranked node1 first, and 'db-2', ranked node2 first.
"
Class {
	#name : 'RZRoutingTest',
	#superclass : 'TestCase',
	#instVars : [
		'gossiper',
		'node',
		'discovery',
		'placement',
		'routing',
		'port'
	],
	#category : 'Rhizome-Discovery-Tests',
	#package : 'Rhizome-Discovery-Tests'
}

{ #category : 'running' }
RZRoutingTest >> member: aHostName busy: aNumber [
	"Another image on that machine, heard of just now; its endpoint is returned."

	| endpoint |
	port := port + 1.
	endpoint := GossipEndpoint address: #[ 127 0 0 1 ] port: port.
	gossiper
		recordMember: endpoint
		values: {
				(RZNode serviceKeyFor: 'apptive-base') -> (aHostName , ':' , port asString).
				(RZNode busyKey -> aNumber) } asDictionary
		seenAt: gossiper clock now.
	^ aHostName , ':' , port asString
]

{ #category : 'running' }
RZRoutingTest >> pools [
	"The host list comes from the node: node1 and node3 are in 'paid', node2 and
	node4 in 'free', node5 names no pool. This machine is node1."

	node hosts: {
			(RZHostDescription name: 'node1' pool: 'paid').
			(RZHostDescription name: 'node2' pool: 'free').
			(RZHostDescription name: 'node3' pool: 'paid').
			(RZHostDescription name: 'node4' pool: 'free').
			(RZHostDescription name: 'node5') }.
	routing
		hostNames: nil;
		ranking:
			(RZScriptedRanking answering: #( 'node2' 'node3' 'node4' 'node1' 'node5' ))
]

{ #category : 'running' }
RZRoutingTest >> setUp [
	super setUp.
	port := 9001.
	gossiper := Gossiper new
		address: #[ 127 0 0 1 ];
		port: 9001;
		yourself.
	gossiper
		recordMember: gossiper localEndpoint
		values: Dictionary new
		seenAt: gossiper clock now.
	gossiper
		stateAt: (RZNode serviceKeyFor: 'apptive-base')
		put: 'node1:3601'.
	node := RZNode new.
	discovery := RZDiscovery on: gossiper.
	placement := (RZLoadPlacement on: discovery)
		random: (RZScriptedRandom answering: #( 0.0 ));
		yourself.
	routing := RZRouting new
		node: node;
		serviceName: 'apptive-base';
		hostNames: #( 'node1' 'node2' 'node3' );
		ownHostName: 'node1';
		ranking: (RZScriptedRanking answering: #( 'node1' 'node2' 'node3' ));
		loadPlacement: placement;
		yourself
]

{ #category : 'tests' }
RZRoutingTest >> testADatabaseIsRankedOverTheMachinesOfItsPool [
	"node2 is first of all machines, and no machine of 'paid': node3 is its primary."

	| decision endpoint |
	self pools.
	self member: 'node2' busy: 0.
	endpoint := self member: 'node3' busy: 4.
	decision := (routing pool: 'paid') decisionFor: 'db-2'.
	self assert: decision isForward.
	self assert: decision endpoint equals: endpoint.
	self assert: decision rank equals: 1.
	self assert: decision rankOneHost equals: 'node3'
]

{ #category : 'tests' }
RZRoutingTest >> testADatabaseOnlyInTheGossipListIsNotOpen [
	"What is published through gossip lags behind; the decision asks the keeper."

	| decision |
	routing ranking: (RZScriptedRanking answering: #( 'node2' 'node1' 'node3' )).
	self member: 'node2' busy: 0.
	node openDatabases: (Dictionary newFrom: { 'db-2' -> #primary }).
	node databaseKeeper: (RZScriptedDatabaseKeeper holding: #(  )).
	decision := routing decisionFor: 'db-2'.
	self assert: decision isForward.
	self deny: decision reason equals: #open
]

{ #category : 'tests' }
RZRoutingTest >> testADatabaseWithoutAPoolBelongsToTheMachinesThatNameNone [
	"This machine is in 'paid': it hands on, and opens nothing where nobody is."

	| decision endpoint |
	self pools.
	decision := routing decisionFor: 'db-2'.
	self assert: decision isRetry.
	self assert: decision reason equals: #pool.
	self assert: decision rankOneHost equals: 'node5'.
	endpoint := self member: 'node5' busy: 0.
	decision := routing decisionFor: 'db-2'.
	self assert: decision isForward.
	self assert: decision endpoint equals: endpoint
]

{ #category : 'tests' }
RZRoutingTest >> testAMachineOfAnotherPoolNeverOpensTheDatabase [
	"Where a machine of the pool would fall back to opening it, this one asks the
	caller to come again - also where the pool has no machine at all."

	| decision |
	self pools.
	self member: 'node3' busy: 0.
	decision := (routing pool: 'free') decisionFor: 'db-2'.
	self assert: decision isRetry.
	self assert: decision reason equals: #pool.
	self assert: decision rankOneHost equals: 'node2'.
	decision := (routing pool: 'enterprise') decisionFor: 'db-2'.
	self assert: decision isRetry.
	self assert: decision reason equals: #pool
]

{ #category : 'tests' }
RZRoutingTest >> testAMachineOfThePoolWithoutAnImageHandsOnWithinThePool [
	"node3 is gone: this machine is next in 'paid' and takes it, as it always did."

	| decision |
	self pools.
	self member: 'node2' busy: 0.
	decision := (routing pool: 'paid') decisionFor: 'db-2'.
	self assert: decision isLocal.
	self assert: decision reason equals: #fallback.
	self assert: decision rank equals: 2
]

{ #category : 'tests' }
RZRoutingTest >> testAMachineRankedBehindThisOneIsNoBetterHome [
	routing ranking: (RZScriptedRanking answering: #( 'node2' 'node1' 'node3' )).
	self member: 'node3' busy: 0.
	self assert: (routing betterHomeFor: 'db-2' excluding: #(  )) isNil
]


{ #category : 'tests' }
RZRoutingTest >> testAMachineWithoutAKnownImageFallsBackToLocal [
	| decision |
	routing ranking: (RZScriptedRanking answering: #( 'node2' 'node1' 'node3' )).
	self member: 'node3' busy: 0.
	decision := routing decisionFor: 'db-2'.
	self assert: decision isLocal.
	self assert: decision reason equals: #fallback.
	self assert: decision rankOneHost equals: 'node2'
]

{ #category : 'tests' }
RZRoutingTest >> testAMachineWithoutAnImageHandsOnToTheNextRank [
	| decision endpoint |
	routing ranking: (RZScriptedRanking answering: #( 'node2' 'node3' 'node1' )).
	endpoint := self member: 'node3' busy: 1.
	decision := routing decisionFor: 'db-2'.
	self assert: decision isForward.
	self assert: decision endpoint equals: endpoint.
	self assert: decision reason equals: #placement.
	self assert: decision rank equals: 2.
	self assert: decision rankOneHost equals: 'node2'
]

{ #category : 'tests' }
RZRoutingTest >> testARoutingWithoutANodeSkipsTheOpenQuestion [
	routing node: nil.
	self assert: (routing decisionFor: 'db-1') reason equals: #placement
]

{ #category : 'tests' }
RZRoutingTest >> testAnExcludedEndpointIsNoHome [
	| dead |
	routing ranking: (RZScriptedRanking answering: #( 'node2' 'node1' 'node3' )).
	dead := self member: 'node2' busy: 0.
	self assert: (routing betterHomeFor: 'db-2' excluding: { dead }) isNil
]


{ #category : 'tests' }
RZRoutingTest >> testAnExcludedEndpointLeavesTheOtherImageOfItsMachine [
	| first second decision |
	routing ranking: (RZScriptedRanking answering: #( 'node2' 'node1' 'node3' )).
	first := self member: 'node2' busy: 0.
	second := self member: 'node2' busy: 5.
	decision := routing decisionFor: 'db-2' excluding: { first }.
	self assert: decision endpoint equals: second.
	self assert: decision rank equals: 1
]

{ #category : 'tests' }
RZRoutingTest >> testAnOpenDatabaseBelongsOnAMachineRankedBeforeThisOne [
	| endpoint better |
	routing ranking: (RZScriptedRanking answering: #( 'node2' 'node1' 'node3' )).
	node databaseKeeper: (RZScriptedDatabaseKeeper holding: #( 'db-2' )).
	endpoint := self member: 'node2' busy: 4.
	better := routing betterHomeFor: 'db-2' excluding: #(  ).
	self assert: better isForward.
	self assert: better endpoint equals: endpoint.
	self assert: better rank equals: 1
]


{ #category : 'tests' }
RZRoutingTest >> testAnOpenDatabaseIsLocalWhateverTheRank [
	| decision |
	routing ranking: (RZScriptedRanking answering: #( 'node2' 'node1' 'node3' )).
	self member: 'node2' busy: 0.
	node databaseKeeper: (RZScriptedDatabaseKeeper holding: #( 'db-2' )).
	decision := routing decisionFor: 'db-2'.
	self assert: decision isLocal.
	self assert: decision reason equals: #open.
	self assert: decision rankOneHost isNil
]

{ #category : 'tests' }
RZRoutingTest >> testAnOpenDatabaseOfAnotherPoolHasItsBetterHomeThere [
	"What is open here stays served here, and the way out is the one a database on
	the wrong machine always had."

	| better endpoint |
	self pools.
	node databaseKeeper: (RZScriptedDatabaseKeeper holding: #( 'db-2' )).
	self assert: ((routing pool: 'free') decisionFor: 'db-2') reason equals: #open.
	endpoint := self member: 'node4' busy: 0.
	better := routing betterHomeFor: 'db-2' excluding: #(  ).
	self assert: better isForward.
	self assert: better endpoint equals: endpoint.
	self assert: better rank equals: 2
]

{ #category : 'tests' }
RZRoutingTest >> testAnotherDatabaseOpenHereDoesNotMakeThisOneLocal [
	| decision |
	routing ranking: (RZScriptedRanking answering: #( 'node2' 'node1' 'node3' )).
	self member: 'node2' busy: 0.
	node databaseKeeper: (RZScriptedDatabaseKeeper holding: #( 'db-1' )).
	decision := routing decisionFor: 'db-2'.
	self assert: decision isForward.
	self assert: decision reason equals: #placement
]

{ #category : 'tests' }
RZRoutingTest >> testAnotherMachineIsForwardedToAnImageThere [
	| decision endpoint |
	routing ranking: (RZScriptedRanking answering: #( 'node2' 'node1' 'node3' )).
	endpoint := self member: 'node2' busy: 4.
	decision := routing decisionFor: 'db-2'.
	self assert: decision isForward.
	self assert: decision endpoint equals: endpoint.
	self assert: decision reason equals: #placement.
	self assert: decision rankOneHost equals: 'node2'.
	self assert: decision busy equals: 4
]

{ #category : 'tests' }
RZRoutingTest >> testAsSecondRankThisMachineTakesItAsFallback [
	| decision |
	routing ranking: (RZScriptedRanking answering: #( 'node2' 'node1' 'node3' )).
	self member: 'node3' busy: 0.
	decision := routing decisionFor: 'db-2'.
	self assert: decision isLocal.
	self assert: decision reason equals: #fallback.
	self assert: decision rank equals: 2
]

{ #category : 'tests' }
RZRoutingTest >> testNoHostListOrNoOwnNameMeansUnplacedAndLocal [
	self member: 'node2' busy: 0.
	routing hostNames: #().
	self assert: (routing decisionFor: 'db-1') isLocal.
	self assert: (routing decisionFor: 'db-1') reason equals: #unplaced.
	routing hostNames: #( 'node1' 'node2' ); ownHostName: nil.
	self assert: (routing decisionFor: 'db-2') isLocal.
	self assert: (routing decisionFor: 'db-2') reason equals: #unplaced.
	routing hostNames: nil.
	self assert: (routing decisionFor: 'db-2') reason equals: #unplaced
]

{ #category : 'tests' }
RZRoutingTest >> testNoLoadPlacementMeansNobodyToHandOnTo [
	routing loadPlacement: nil.
	self assert: (routing decisionFor: 'db-1') reason equals: #placement.
	routing ranking: (RZScriptedRanking answering: #( 'node2' 'node1' 'node3' )).
	self assert: (routing decisionFor: 'db-2') reason equals: #fallback.
	self assert: (routing decisionFor: 'db-2') isLocal
]

{ #category : 'tests' }
RZRoutingTest >> testOnItsOwnMachineAClearlyLighterImageTakesTheRequest [
	| decision endpoint |
	gossiper stateAt: RZNode busyKey put: 9.
	endpoint := self member: 'node1' busy: 2.
	decision := routing decisionFor: 'db-1'.
	self assert: decision isForward.
	self assert: decision endpoint equals: endpoint.
	self assert: decision reason equals: #load.
	self assert: decision rankOneHost equals: 'node1'.
	self assert: decision busy equals: 2
]

{ #category : 'tests' }
RZRoutingTest >> testOnItsOwnMachineWithNobodyLighterItStaysLocal [
	| decision |
	gossiper stateAt: RZNode busyKey put: 3.
	self member: 'node1' busy: 3.
	decision := routing decisionFor: 'db-1'.
	self assert: decision isLocal.
	self assert: decision reason equals: #placement.
	self assert: decision rankOneHost equals: 'node1'
]

{ #category : 'tests' }
RZRoutingTest >> testOnItsPrimaryADatabaseStays [
	self member: 'node2' busy: 0.
	self member: 'node3' busy: 0.
	self assert: (routing betterHomeFor: 'db-1' excluding: #(  )) isNil
]


{ #category : 'tests' }
RZRoutingTest >> testOnlyTheFirstThreeRanksAreAsked [
	| decision |
	routing
		hostNames: #( 'node1' 'node2' 'node3' 'node4' );
		ranking: (RZScriptedRanking answering: #( 'node2' 'node3' 'node4' 'node1' )).
	decision := routing decisionFor: 'db-2'.
	self assert: decision isLocal.
	self assert: decision reason equals: #fallback.
	self assert: decision rank isNil
]

{ #category : 'tests' }
RZRoutingTest >> testTheLoadSwitchBelongsToTheLoadPlacementItIsHanded [
	"Built anew for each question, a changed switch counts at once."

	gossiper stateAt: RZNode busyKey put: 9.
	self member: 'node1' busy: 0.
	routing loadPlacement: ((RZLoadPlacement on: discovery) byLoad: true; yourself).
	self assert: (routing decisionFor: 'db-1') reason equals: #load.
	routing loadPlacement: ((RZLoadPlacement on: discovery) byLoad: false; yourself).
	self assert: (routing decisionFor: 'db-1') reason equals: #placement
]

{ #category : 'tests' }
RZRoutingTest >> testTheNodesValuesRouteAsGivenOnesDo [
	"A routing that was handed no host list, no own name and no ranking reads them
	from the node, and decides as the one that was handed the same."

	| given fromNode endpoint |
	endpoint := self member: 'node2' busy: 4.
	given := routing
		         ranking: (RZScriptedRanking answering: #( 'node2' 'node1' 'node3' ));
		         decisionFor: 'db-2'.
	node
		hostNames: #( 'node1' 'node2' 'node3' );
		ownHostName: 'node1';
		ranking: (RZScriptedRanking answering: #( 'node2' 'node1' 'node3' )).
	fromNode := RZRouting new
		            node: node;
		            serviceName: 'apptive-base';
		            loadPlacement: placement;
		            decisionFor: 'db-2'.
	self assert: fromNode isForward.
	self assert: fromNode endpoint equals: endpoint.
	self assert: fromNode endpoint equals: given endpoint.
	self assert: fromNode reason equals: given reason.
	self assert: fromNode rankOneHost equals: 'node2'
]

{ #category : 'tests' }
RZRoutingTest >> testTheRankIsAskedForTheDatabaseInQuestion [
	| ranking |
	ranking := RZScriptedRanking answering: #( 'node1' 'node2' ).
	routing ranking: ranking.
	routing decisionFor: 'db-77'.
	self assert: ranking lastKey equals: 'db-77'
]

{ #category : 'tests' }
RZRoutingTest >> testTheThirdRankHandsToTheSecondWhileTheFirstIsGone [
	| endpoint better |
	routing ranking: (RZScriptedRanking answering: #( 'node2' 'node3' 'node1' )).
	endpoint := self member: 'node3' busy: 0.
	better := routing betterHomeFor: 'db-2' excluding: #(  ).
	self assert: better endpoint equals: endpoint.
	self assert: better rank equals: 2
]


{ #category : 'tests' }
RZRoutingTest >> testValuesThatWereGivenWinOverTheNodes [

	node
		hostNames: #( 'other' );
		ownHostName: 'other'.
	node ranking: (RZScriptedRanking answering: #( 'other' )).
	self assert: (routing decisionFor: 'db-1') reason equals: #placement.
	self assert: (routing decisionFor: 'db-1') rankOneHost equals: 'node1'
]

{ #category : 'tests' }
RZRoutingTest >> testWithItsMachineExcludedTheNextRankTakesIt [
	| dead next decision |
	routing ranking: (RZScriptedRanking answering: #( 'node2' 'node3' 'node1' )).
	dead := self member: 'node2' busy: 0.
	next := self member: 'node3' busy: 0.
	decision := routing decisionFor: 'db-2' excluding: { dead }.
	self assert: decision endpoint equals: next.
	self assert: decision rank equals: 2
]

{ #category : 'tests' }
RZRoutingTest >> testWithoutAHostListOrAnyoneToAskADatabaseStays [
	routing ranking: (RZScriptedRanking answering: #( 'node2' 'node1' 'node3' )).
	self member: 'node2' busy: 0.
	routing hostNames: #(  ).
	self assert: (routing betterHomeFor: 'db-2' excluding: #(  )) isNil.
	routing
		hostNames: #( 'node1' 'node2' );
		loadPlacement: nil.
	self assert: (routing betterHomeFor: 'db-2' excluding: #(  )) isNil
]


{ #category : 'tests' }
RZRoutingTest >> testWithoutAKeeperNothingIsOpen [
	| decision |
	node openDatabases: (Dictionary newFrom: { 'db-1' -> #primary }).
	decision := routing decisionFor: 'db-1'.
	self deny: decision reason equals: #open.
	self assert: decision reason equals: #placement
]

{ #category : 'tests' }
RZRoutingTest >> testWithoutPoolsInTheHostListEveryMachineIsRanked [
	| decision endpoint |
	node hostNames: #( 'node1' 'node2' 'node3' ).
	routing
		hostNames: nil;
		ranking: (RZScriptedRanking answering: #( 'node2' 'node1' 'node3' )).
	endpoint := self member: 'node2' busy: 0.
	decision := routing decisionFor: 'db-2'.
	self assert: decision isForward.
	self assert: decision endpoint equals: endpoint.
	self assert: node pool isNil
]
