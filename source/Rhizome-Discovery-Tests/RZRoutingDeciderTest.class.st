"
Where a database goes, one test for each line of the decision. The ranking is scripted (RZScriptedRanking), so no hash is involved, and the load placement is a real one over a gossiper filled by hand, with a scripted random; what RZLoadPlacementTest already checks - which image is chosen - is not checked again here, only that the decision carries what was chosen.

This image is node1:3601. The databases are 'db-1', ranked node1 first, and 'db-2', ranked node2 first.
"
Class {
	#name : 'RZRoutingDeciderTest',
	#superclass : 'TestCase',
	#instVars : [
		'gossiper',
		'node',
		'discovery',
		'placement',
		'decider',
		'port'
	],
	#category : 'Rhizome-Discovery-Tests',
	#package : 'Rhizome-Discovery-Tests'
}

{ #category : 'running' }
RZRoutingDeciderTest >> member: aHostName busy: aNumber [
	"Another image on that machine, heard of just now; its endpoint is returned."

	| state endpoint |
	port := port + 1.
	endpoint := GossipEndpoint address: #[ 127 0 0 1 ] port: port.
	state := gossiper endpoints newEndpointStateFor: endpoint.
	state
		applicationStateAt: (RZNode serviceKeyFor: 'apptive-base')
		put: aHostName , ':' , port asString.
	state applicationStateAt: RZNode busyKey put: aNumber.
	state seenAt: gossiper clock now.
	^ aHostName , ':' , port asString
]

{ #category : 'running' }
RZRoutingDeciderTest >> setUp [
	super setUp.
	port := 9001.
	gossiper := Gossiper new
		address: #[ 127 0 0 1 ];
		port: 9001;
		yourself.
	gossiper localEndpointState seenAt: gossiper clock now.
	gossiper
		stateAt: (RZNode serviceKeyFor: 'apptive-base')
		put: 'node1:3601'.
	node := RZNode new.
	discovery := RZDiscovery on: gossiper.
	placement := (RZLoadPlacement on: discovery)
		random: (RZScriptedRandom answering: #( 0.0 ));
		yourself.
	decider := RZRoutingDecider new
		node: node;
		serviceName: 'apptive-base';
		hostNames: #( 'node1' 'node2' 'node3' );
		ownHostName: 'node1';
		ranking: (RZScriptedRanking answering: #( 'node1' 'node2' 'node3' ));
		loadPlacement: placement;
		yourself
]

{ #category : 'tests' }
RZRoutingDeciderTest >> testADatabaseOnlyInTheGossipListIsNotOpen [
	"What is published through gossip lags behind; the decision asks the keeper."

	| decision |
	decider ranking: (RZScriptedRanking answering: #( 'node2' 'node1' 'node3' )).
	self member: 'node2' busy: 0.
	node openDatabases: (Dictionary newFrom: { 'db-2' -> #primary }).
	node databaseKeeper: (RZScriptedDatabaseKeeper holding: #(  )).
	decision := decider decisionFor: 'db-2'.
	self assert: decision isForward.
	self deny: decision reason equals: #open
]

{ #category : 'tests' }
RZRoutingDeciderTest >> testADeciderWithoutANodeSkipsTheOpenQuestion [
	decider node: nil.
	self assert: (decider decisionFor: 'db-1') reason equals: #placement
]

{ #category : 'tests' }
RZRoutingDeciderTest >> testAMachineWithoutAKnownImageFallsBackToLocal [
	| decision |
	decider ranking: (RZScriptedRanking answering: #( 'node2' 'node1' 'node3' )).
	self member: 'node3' busy: 0.
	decision := decider decisionFor: 'db-2'.
	self assert: decision isLocal.
	self assert: decision reason equals: #fallback.
	self assert: decision rankOneHost equals: 'node2'
]

{ #category : 'tests' }
RZRoutingDeciderTest >> testAnOpenDatabaseIsLocalWhateverTheRank [
	| decision |
	decider ranking: (RZScriptedRanking answering: #( 'node2' 'node1' 'node3' )).
	self member: 'node2' busy: 0.
	node databaseKeeper: (RZScriptedDatabaseKeeper holding: #( 'db-2' )).
	decision := decider decisionFor: 'db-2'.
	self assert: decision isLocal.
	self assert: decision reason equals: #open.
	self assert: decision rankOneHost isNil
]

{ #category : 'tests' }
RZRoutingDeciderTest >> testAnotherDatabaseOpenHereDoesNotMakeThisOneLocal [
	| decision |
	decider ranking: (RZScriptedRanking answering: #( 'node2' 'node1' 'node3' )).
	self member: 'node2' busy: 0.
	node databaseKeeper: (RZScriptedDatabaseKeeper holding: #( 'db-1' )).
	decision := decider decisionFor: 'db-2'.
	self assert: decision isForward.
	self assert: decision reason equals: #placement
]

{ #category : 'tests' }
RZRoutingDeciderTest >> testAnotherMachineIsForwardedToAnImageThere [
	| decision endpoint |
	decider ranking: (RZScriptedRanking answering: #( 'node2' 'node1' 'node3' )).
	endpoint := self member: 'node2' busy: 4.
	decision := decider decisionFor: 'db-2'.
	self assert: decision isForward.
	self assert: decision endpoint equals: endpoint.
	self assert: decision reason equals: #placement.
	self assert: decision rankOneHost equals: 'node2'.
	self assert: decision busy equals: 4
]

{ #category : 'tests' }
RZRoutingDeciderTest >> testNoHostListOrNoOwnNameMeansUnplacedAndLocal [
	self member: 'node2' busy: 0.
	decider hostNames: #().
	self assert: (decider decisionFor: 'db-1') isLocal.
	self assert: (decider decisionFor: 'db-1') reason equals: #unplaced.
	decider hostNames: #( 'node1' 'node2' ); ownHostName: nil.
	self assert: (decider decisionFor: 'db-2') isLocal.
	self assert: (decider decisionFor: 'db-2') reason equals: #unplaced.
	decider hostNames: nil.
	self assert: (decider decisionFor: 'db-2') reason equals: #unplaced
]

{ #category : 'tests' }
RZRoutingDeciderTest >> testNoLoadPlacementMeansNobodyToHandOnTo [
	decider loadPlacement: nil.
	self assert: (decider decisionFor: 'db-1') reason equals: #placement.
	decider ranking: (RZScriptedRanking answering: #( 'node2' 'node1' 'node3' )).
	self assert: (decider decisionFor: 'db-2') reason equals: #fallback.
	self assert: (decider decisionFor: 'db-2') isLocal
]

{ #category : 'tests' }
RZRoutingDeciderTest >> testOnItsOwnMachineAClearlyLighterImageTakesTheRequest [
	| decision endpoint |
	gossiper stateAt: RZNode busyKey put: 9.
	endpoint := self member: 'node1' busy: 2.
	decision := decider decisionFor: 'db-1'.
	self assert: decision isForward.
	self assert: decision endpoint equals: endpoint.
	self assert: decision reason equals: #load.
	self assert: decision rankOneHost equals: 'node1'.
	self assert: decision busy equals: 2
]

{ #category : 'tests' }
RZRoutingDeciderTest >> testOnItsOwnMachineWithNobodyLighterItStaysLocal [
	| decision |
	gossiper stateAt: RZNode busyKey put: 3.
	self member: 'node1' busy: 3.
	decision := decider decisionFor: 'db-1'.
	self assert: decision isLocal.
	self assert: decision reason equals: #placement.
	self assert: decision rankOneHost equals: 'node1'
]

{ #category : 'tests' }
RZRoutingDeciderTest >> testTheLoadSwitchBelongsToTheLoadPlacementItIsHanded [
	"Built anew for each question, a changed switch counts at once."

	gossiper stateAt: RZNode busyKey put: 9.
	self member: 'node1' busy: 0.
	decider loadPlacement: ((RZLoadPlacement on: discovery) byLoad: true; yourself).
	self assert: (decider decisionFor: 'db-1') reason equals: #load.
	decider loadPlacement: ((RZLoadPlacement on: discovery) byLoad: false; yourself).
	self assert: (decider decisionFor: 'db-1') reason equals: #placement
]

{ #category : 'tests' }
RZRoutingDeciderTest >> testTheNodesValuesDecideAsGivenOnesDo [
	"A decider that was handed no host list, no own name and no ranking reads them
	from the node, and decides as the one that was handed the same."

	| given fromNode endpoint |
	endpoint := self member: 'node2' busy: 4.
	given := decider
		         ranking: (RZScriptedRanking answering: #( 'node2' 'node1' 'node3' ));
		         decisionFor: 'db-2'.
	node
		hostNames: #( 'node1' 'node2' 'node3' );
		ownHostName: 'node1';
		ranking: (RZScriptedRanking answering: #( 'node2' 'node1' 'node3' )).
	fromNode := RZRoutingDecider new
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
RZRoutingDeciderTest >> testTheRankIsAskedForTheDatabaseInQuestion [
	| ranking |
	ranking := RZScriptedRanking answering: #( 'node1' 'node2' ).
	decider ranking: ranking.
	decider decisionFor: 'db-77'.
	self assert: ranking lastKey equals: 'db-77'
]

{ #category : 'tests' }
RZRoutingDeciderTest >> testTheSetterApptiveCommonStillCallsReachesTheRanking [
	"#ranker: is a forwarder to #ranking: until apptive-common is changed."

	| ranking |
	ranking := RZScriptedRanking answering: #( 'node1' 'node2' ).
	decider ranker: ranking.
	self assert: decider ranking == ranking.
	decider decisionFor: 'db-78'.
	self assert: ranking lastKey equals: 'db-78'
]

{ #category : 'tests' }
RZRoutingDeciderTest >> testValuesThatWereGivenWinOverTheNodes [

	node
		hostNames: #( 'other' );
		ownHostName: 'other'.
	node ranking: (RZScriptedRanking answering: #( 'other' )).
	self assert: (decider decisionFor: 'db-1') reason equals: #placement.
	self assert: (decider decisionFor: 'db-1') rankOneHost equals: 'node1'
]

{ #category : 'tests' }
RZRoutingDeciderTest >> testWithoutAKeeperNothingIsOpen [
	| decision |
	node openDatabases: (Dictionary newFrom: { 'db-1' -> #primary }).
	decision := decider decisionFor: 'db-1'.
	self deny: decision reason equals: #open.
	self assert: decision reason equals: #placement
]
