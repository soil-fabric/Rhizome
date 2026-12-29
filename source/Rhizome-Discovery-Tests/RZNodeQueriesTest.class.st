"
What a node answers about the cluster from memory: its members, the nodes and hosts of a service, the primary host of a key and the ranking behind it, the nodes by load, who holds a database open - and the composed question, who serves a service for a key, as an ordered list of endpoints.

No sockets: members are put into the gossiper by hand, as an arriving delta would leave them. The ranking is scripted (RZScriptedRanking), so no hash is involved: for every key the hosts rank node2, node3, node1. Every member serves 'apptive-base' at the host it is on and the port it is given.
"
Class {
	#name : 'RZNodeQueriesTest',
	#superclass : 'TestCase',
	#instVars : [
		'host',
		'node',
		'gossiper'
	],
	#category : 'Rhizome-Discovery-Tests',
	#package : 'Rhizome-Discovery-Tests'
}

{ #category : 'running' }
RZNodeQueriesTest >> member: aGossipPort on: aHostName busy: aNumber [
	"Another image on that machine, heard of just now; its gossip endpoint is returned."

	^ self member: aGossipPort on: aHostName busy: aNumber heardAgo: 0 seconds
]

{ #category : 'running' }
RZNodeQueriesTest >> member: aGossipPort on: aHostName busy: aNumber heardAgo: aDuration [

	| endpoint |
	endpoint := GossipEndpoint address: #[ 127 0 0 1 ] port: aGossipPort.
	gossiper
		recordMember: endpoint
		values: {
				(RZNode serviceKeyFor: 'apptive-base') -> (aHostName , ':' , aGossipPort asString).
				(RZNode busyKey -> aNumber) } asDictionary
		seenAt: gossiper clock now - aDuration.
	^ endpoint
]

{ #category : 'running' }
RZNodeQueriesTest >> member: anEndpoint opens: anId as: aRole [

	gossiper
		recordMember: anEndpoint
		values: { (RZNode databaseKeyFor: anId) -> aRole } asDictionary
		seenAt: nil
]

{ #category : 'running' }
RZNodeQueriesTest >> setUp [
	super setUp.
	host := RZLocalHost name: #node1 address: '127.0.0.1'.
	node := RZLocalNode port: 4850.
	host addNode: node.
	gossiper := Gossiper new
		            port: 9001;
		            yourself.
	node gossiper: gossiper.
	"A gossiper knows nobody, not even itself, until it first touches its own state."
	gossiper
		recordMember: gossiper localEndpoint
		values: Dictionary new
		seenAt: nil.
	node
		hostNames: #( 'node1' 'node2' 'node3' );
		ranking: (RZScriptedRanking answering: #( 'node2' 'node3' 'node1' ))
]

{ #category : 'tests' }
RZNodeQueriesTest >> testAHostEntryKeepsWhatElseWasSaidAboutIt [
	| entry |
	node configureFrom: (Dictionary newFrom: { ('hosts' -> {
				  (Dictionary newFrom: {
						   ('name' -> 'alpha').
						   ('pool' -> ' paid ').
						   ('location' -> 'fra') }) }) }).
	entry := node hosts first.
	self assert: entry name equals: 'alpha'.
	self assert: entry pool equals: 'paid'.
	self assert: (entry properties at: 'location') equals: 'fra'.
	self
		should: [
			node configureFrom:
				(Dictionary newFrom: { ('hosts' -> { (Dictionary newFrom: { ('pool' -> 'paid') }) }) }) ]
		raise: Error
]

{ #category : 'tests' }
RZNodeQueriesTest >> testAMachineWhoseImagesAllSaidGoodbyeIsNoMachineOfTheService [
	| leaving |
	self member: 9101 on: 'node3' busy: 1.
	leaving := self member: 9102 on: 'node2' busy: 1.
	gossiper
		recordMember: leaving
		values: { RZNode leavingKey -> true } asDictionary
		seenAt: nil.
	self assert: (node hostsOfService: 'apptive-base') equals: #( 'node3' )
]

{ #category : 'tests' }
RZNodeQueriesTest >> testAMemberOutsideTheFreshnessIsLeftOut [

	| stale |
	self member: 9101 on: 'node2' busy: 1.
	stale := self member: 9102 on: 'node2' busy: 0 heardAgo: 40 seconds.
	self member: stale opens: 'db-1' as: #primary.
	self
		assert: (node endpointsServing: 'apptive-base' forKey: 'db-1')
		equals: #( 'node2:9101' ).
	self assert: (node endpointsServing: 'apptive-base') equals: #( 'node2:9101' ).
	self assert: (node hostsOfService: 'apptive-base') equals: #( 'node2' ).
	self assert: (node membersOffering: 'apptive-base') size equals: 2
]

{ #category : 'tests' }
RZNodeQueriesTest >> testAMemberThatSaidGoodbyeIsLeftOut [
	| leaving |
	self member: 9101 on: 'node2' busy: 5.
	leaving := self member: 9102 on: 'node2' busy: 0.
	self member: leaving opens: 'db-1' as: #primary.
	gossiper
		recordMember: leaving
		values: { RZNode leavingKey -> true } asDictionary
		seenAt: nil.
	self
		assert: (node endpointsServing: 'apptive-base' forKey: 'db-1')
		equals: #( 'node2:9101' ).
	self assert: (node endpointsServing: 'apptive-base') equals: #( 'node2:9101' )
]

{ #category : 'tests' }
RZNodeQueriesTest >> testAnEndpointAppearsOnceWhenTheHolderIsOnThePrimaryHost [

	| holder |
	self member: 9101 on: 'node2' busy: 5.
	holder := self member: 9102 on: 'node2' busy: 3.
	self member: holder opens: 'db-1' as: #primary.
	self
		assert: (node endpointsServing: 'apptive-base' forKey: 'db-1')
		equals: #( 'node2:9102' 'node2:9101' )
]

{ #category : 'tests' }
RZNodeQueriesTest >> testConfigureFromHandsTheClusterToTheGossiper [

	node configureFrom: (Dictionary newFrom: { 'cluster' -> 'alpha' }).
	self assert: node gossiper cluster equals: 'alpha'
]

{ #category : 'tests' }
RZNodeQueriesTest >> testConfigureFromKeepsTheDefaultClusterWhenNoneIsNamed [
	"What a gossiper that was not told a cluster has is asserted here: the default, so a gossiper of its own."

	node gossiper: Gossiper new.
	node configureFrom: (Dictionary newFrom: { 'cluster' -> ' ' }).
	self assert: node gossiper cluster equals: node gossiper defaultCluster
]

{ #category : 'tests' }
RZNodeQueriesTest >> testConfigureFromTakesHostsAsACollection [

	node configureFrom: (Dictionary newFrom: { 'hosts' -> #( 'alpha' 'beta' ) }).
	self assert: node hostNames equals: #( 'alpha' 'beta' )
]

{ #category : 'tests' }
RZNodeQueriesTest >> testConfigureFromTakesHostsWithTheirPools [
	"A bare name among them is a machine that names no pool."

	node configureFrom: (Dictionary newFrom: { ('hosts' -> {
				  (Dictionary newFrom: { ('name' -> 'node1'). ('pool' -> 'paid') }).
				  (Dictionary newFrom: { ('name' -> 'node2'). ('pool' -> 'free') }).
				  (Dictionary newFrom: { ('name' -> 'node3'). ('pool' -> 'paid') }).
				  (Dictionary newFrom: { ('name' -> 'node4') }).
				  'node5' }) }).
	self
		assert: node hostNames
		equals: #( 'node1' 'node2' 'node3' 'node4' 'node5' ).
	self assert: (node hostNamesInPool: 'paid') equals: #( 'node1' 'node3' ).
	self assert: (node hostNamesInPool: 'free') equals: #( 'node2' ).
	self assert: (node hostNamesInPool: nil) equals: #( 'node4' 'node5' ).
	self assertEmpty: (node hostNamesInPool: 'enterprise')
]

{ #category : 'tests' }
RZNodeQueriesTest >> testConfigureFromTakesWhatItKnowsAndReadsPastTheRest [

	node configureFrom: (Dictionary newFrom: {
				 'seeds' -> '10.10.1.2, 10.10.1.3:1999'.
				 'hosts' -> 'alpha, beta ,gamma,'.
				 'freshness' -> 45.
				 'unknownKey' -> 17 }).
	self assert: node seeds size equals: 2.
	self assert: node hostNames equals: #( 'alpha' 'beta' 'gamma' ).
	self assert: node freshness equals: 45 seconds
]

{ #category : 'tests' }
RZNodeQueriesTest >> testConfigureFromWithNothingInItChangesNothing [

	| seeds |
	node seeds: { RZDiscovery seedFrom: '10.10.1.2' }.
	seeds := node seeds.
	node configureFrom: Dictionary new.
	self assert: node seeds equals: seeds.
	self assert: node hostNames equals: #( 'node1' 'node2' 'node3' ).
	self assert: node freshness equals: RZNode defaultFreshness
]

{ #category : 'tests' }
RZNodeQueriesTest >> testHostsOfAServiceAreEachOnceAndOrderedByName [

	self member: 9101 on: 'node3' busy: 1.
	self member: 9102 on: 'node2' busy: 1.
	self member: 9103 on: 'node3' busy: 1.
	self
		assert: (node hostsOfService: 'apptive-base')
		equals: #( 'node2' 'node3' ).
	self assertEmpty: (node hostsOfService: 'other')
]

{ #category : 'tests' }
RZNodeQueriesTest >> testNoHostListRanksTheHostsTheServiceIsOn [

	self member: 9101 on: 'node1' busy: 0.
	self member: 9102 on: 'node3' busy: 0.
	node hostNames: #(  ).
	self
		assert: (node endpointsServing: 'apptive-base' forKey: 'db-1')
		equals: #( 'node3:9102' 'node1:9101' ).
	self assert: (node primaryHostForKey: 'db-1') isNil
]

{ #category : 'tests' }
RZNodeQueriesTest >> testNodesOfAHostAreOrderedByLoad [

	self member: 9101 on: 'node2' busy: 6.
	self member: 9102 on: 'node2' busy: 2.
	self member: 9103 on: 'node3' busy: 0.
	self
		assert: ((node candidatesByLoadServing: 'apptive-base' onHost: 'node2')
				 collect: #key)
		equals: #( 'node2:9102' 'node2:9101' )
]

{ #category : 'tests' }
RZNodeQueriesTest >> testNodesOfAServiceAreOrderedByLoadAndEqualOnesByEndpoint [

	self member: 9101 on: 'node2' busy: 6.
	self member: 9102 on: 'node3' busy: 2.
	self member: 9104 on: 'node1' busy: 2.
	self
		assert: (node candidatesByLoadServing: 'apptive-base')
		equals: { 'node1:9104' -> 2. 'node3:9102' -> 2. 'node2:9101' -> 6 }.
	self
		assert: (node endpointsServing: 'apptive-base')
		equals: #( 'node1:9104' 'node3:9102' 'node2:9101' ).
	self assertEmpty: (node endpointsServing: 'other')
]

{ #category : 'tests' }
RZNodeQueriesTest >> testSayingGoodbyeMarksTheOwnImage [
	self deny: (node discovery isLeaving: gossiper localEndpoint).
	node sayGoodbye.
	self assert: (node discovery isLeaving: gossiper localEndpoint)
]

{ #category : 'tests' }
RZNodeQueriesTest >> testTheKeyOrdersOpenFirstThenThePrimaryHostByLoadThenTheRank [

	| secondary primary |
	self member: 9103 on: 'node2' busy: 4.
	self member: 9104 on: 'node2' busy: 2.
	self member: 9105 on: 'node1' busy: 0.
	self member: 9106 on: 'node3' busy: 3.
	secondary := self member: 9101 on: 'node3' busy: 1.
	primary := self member: 9102 on: 'node3' busy: 0.
	self member: secondary opens: 'db-1' as: #secondary.
	self member: primary opens: 'db-1' as: #primary.
	self
		assert: (node endpointsServing: 'apptive-base' forKey: 'db-1')
		equals: #( 'node3:9102' 'node3:9101' 'node2:9104' 'node2:9103' 'node3:9106' 'node1:9105' )
]

{ #category : 'tests' }
RZNodeQueriesTest >> testTheNodeRanksItsHostsForAKey [

	self assert: (node primaryHostForKey: 'db-1') equals: 'node2'.
	self
		assert: (node rankedHostsForKey: 'db-1')
		equals: #( 'node2' 'node3' 'node1' )
]

{ #category : 'tests' }
RZNodeQueriesTest >> testTheNodesFreshnessIsTheDefaultOfTheQuestions [

	self member: 9101 on: 'node2' busy: 1 heardAgo: 40 seconds.
	self assertEmpty: (node endpointsServing: 'apptive-base').
	node freshness: 60 seconds.
	self assert: (node endpointsServing: 'apptive-base') equals: #( 'node2:9101' )
]

{ #category : 'tests' }
RZNodeQueriesTest >> testThePoolOfANodeIsThePoolOfItsMachine [
	"This node is on node1."

	self assert: node pool isNil.
	node hosts: {
			(RZHostDescription name: 'node1' pool: 'paid').
			(RZHostDescription name: 'node2' pool: 'free') }.
	self assert: node pool equals: 'paid'.
	node ownHostName: 'node2'.
	self assert: node pool equals: 'free'.
	node ownHostName: 'elsewhere'.
	self assert: node pool isNil
]

{ #category : 'tests' }
RZNodeQueriesTest >> testWhoHoldsADatabaseOpenAndTheMembersOfTheCluster [

	| holder |
	holder := self member: 9101 on: 'node2' busy: 1.
	self member: 9102 on: 'node2' busy: 1.
	self member: holder opens: 'db-1' as: #primary.
	self assert: (node membersWithDatabaseOpen: 'db-1') asArray equals: { holder }.
	self assertEmpty: (node membersWithDatabaseOpen: 'db-2').
	self assert: node members size equals: 3
]

{ #category : 'tests' }
RZNodeQueriesTest >> testWithoutAGossiperEveryQueryIsEmpty [

	| lonely |
	lonely := RZNode new.
	lonely hostNames: #( 'node1' 'node2' ); ranking: (RZScriptedRanking answering: #( 'node1' )).
	self assertEmpty: lonely members.
	self assertEmpty: (lonely membersOffering: 'apptive-base').
	self assertEmpty: (lonely hostsOfService: 'apptive-base').
	self assertEmpty: (lonely candidatesByLoadServing: 'apptive-base').
	self assertEmpty: (lonely candidatesByLoadServing: 'apptive-base' onHost: 'node1').
	self assertEmpty: (lonely membersWithDatabaseOpen: 'db-1').
	self assertEmpty: (lonely endpointsServing: 'apptive-base').
	self assertEmpty: (lonely endpointsServing: 'apptive-base' forKey: 'db-1').
	self assertEmpty: (RZNode new rankedHostsForKey: 'db-1')
]
