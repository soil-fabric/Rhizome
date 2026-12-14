"
A node with a great many open databases on the scuttlebutt protocol, over the loopback network of Gossip: two hundred of them, each a key of some fifty bytes, and a hundred of them closed at once. Nothing here waits: a round is every gossiper speaking once, and the grace period of a deletion, ten minutes, passes with the clocks of the gossipers, which the test moves.

The budget is the 1200 of the gossiper, every gossiper has a Random with a seed. The test relies on GossipLoopbackNetwork and GossipManualClock of Gossip-Tests and on nothing of the image.
"
Class {
	#name : 'RZNodeManyDatabasesTest',
	#superclass : 'TestCase',
	#instVars : [
		'network',
		'node',
		'start'
	],
	#category : 'Rhizome-Discovery-Tests',
	#package : 'Rhizome-Discovery-Tests'
}

{ #category : 'running' }
RZNodeManyDatabasesTest >> advanceAll: aDuration [

	network gossipers do: [ :each | each clock advanceBy: aDuration ]
]

{ #category : 'running' }
RZNodeManyDatabasesTest >> allAs: aRole from: aFirst to: aLast [
	"The ids of that range, each in that role."

	| all |
	all := Dictionary new.
	aFirst to: aLast do: [ :each | all at: (self idNumber: each) put: aRole ].
	^ all
]

{ #category : 'running' }
RZNodeManyDatabasesTest >> idNumber: anInteger [
	"An id as long as the ones of the databases: twenty-four characters."

	^ '0123456789abcdef0123' , (anInteger printPaddedWith: $0 to: 4)
]

{ #category : 'running' }
RZNodeManyDatabasesTest >> prepare: aGossiper index: anIndex [

	aGossiper budget: 1200.
	aGossiper random: (Random seed: anIndex).
	aGossiper clock: (GossipManualClock from: start).
	aGossiper tombstoneGracePeriod: 10 minutes
]

{ #category : 'running' }
RZNodeManyDatabasesTest >> readerSees: aGossiper [
	"How many databases this gossiper reads of the writer."

	^ (RZDiscovery on: aGossiper) openDatabasesOf: node gossipEndpoint
]

{ #category : 'running' }
RZNodeManyDatabasesTest >> roundsUntil: aBlock limit: aLimit [
	"How many rounds it took, or the limit plus one."

	0 to: aLimit do: [ :each |
		aBlock value ifTrue: [ ^ each ].
		network roundsTimes: 1 ].
	^ aLimit + 1
]

{ #category : 'running' }
RZNodeManyDatabasesTest >> setUp [
	super setUp.
	start := DateAndTime year: 2026 month: 12 day: 14.
	network := GossipLoopbackNetwork clusterOf: 3 protocol: #scuttlebutt.
	network gossipers withIndexDo: [ :each :index |
		self prepare: each index: index ].
	node := RZLocalNode port: 4850.
	(RZLocalHost name: #node1 address: '10.0.0.1') addNode: node.
	"RZNode>>gossiper: would give the gossiper the address as the resolver hands it
	out, a socket address, which the loopback network does not know it by; what is
	tested here is what the node says through it, so the gossiper is put in as it is."
	node instVarNamed: 'gossiper' put: network gossipers first
]

{ #category : 'tests' }
RZNodeManyDatabasesTest >> testAHundredClosedAtOnceAreGoneWithoutATraceAfterTheGrace [

	| closed readers |
	readers := network gossipers allButFirst.
	node hasOpenDatabases: (self allAs: #primary from: 1 to: 200).
	self assert: (self roundsUntil: [ readers allSatisfy: [ :each | (self readerSees: each) size = 200 ] ] limit: 40) <= 40.
	node hasOpenDatabases: (self allAs: #primary from: 101 to: 200).
	self assert: (self roundsUntil: [ readers allSatisfy: [ :each | (self readerSees: each) size = 100 ] ] limit: 40) <= 40.
	closed := self idNumber: 7.
	readers do: [ :each |
		self deny: ((RZDiscovery on: each) holdsDatabase: closed on: node gossipEndpoint) ].
	self assert: (network gossipers first protocol table ownState numberOfTombstones) equals: 100.
	self advanceAll: 11 minutes.
	network roundsTimes: 4.
	network gossipers do: [ :each | | table |
		table := each protocol table.
		table addresses do: [ :address |
			self assert: (table memberAt: address ifAbsent: [ nil ]) numberOfTombstones equals: 0 ] ].
	readers do: [ :each | self assert: (self readerSees: each) size equals: 100 ]
]

{ #category : 'tests' }
RZNodeManyDatabasesTest >> testAMemberThatJoinsAfterTheClearingNeverSeesTheClosedOnes [

	| new |
	node hasOpenDatabases: (self allAs: #primary from: 1 to: 200).
	network roundsTimes: 30.
	node hasOpenDatabases: (self allAs: #primary from: 101 to: 200).
	network roundsTimes: 10.
	self advanceAll: 11 minutes.
	network roundsTimes: 4.
	new := network addGossiperNumber: 4 protocol: #scuttlebutt.
	self prepare: new index: 99.
	new clock: (GossipManualClock from: start + 11 minutes).
	new seedNodes: ((network gossipers first: 2) collect: #localEndpoint).
	self assert: (self roundsUntil: [ (self readerSees: new) size = 100 ] limit: 40) <= 40.
	self deny: ((RZDiscovery on: new) holdsDatabase: (self idNumber: 7) on: node gossipEndpoint)
]

{ #category : 'tests' }
RZNodeManyDatabasesTest >> testTwoHundredOpenDatabasesPassWithoutADatagramOverTheBudget [

	| new rounds |
	node hasOpenDatabases: (self allAs: #primary from: 1 to: 200).
	self assert: (self roundsUntil: [
			 network gossipers allSatisfy: [ :each |
				 (self readerSees: each) size = 200 ] ] limit: 60) <= 60.
	network datagrams do: [ :each | self assert: each second <= 1200 ].
	new := network addGossiperNumber: 4 protocol: #scuttlebutt.
	self prepare: new index: 99.
	new seedNodes: ((network gossipers first: 2) collect: #localEndpoint).
	network forgetDatagrams.
	rounds := self roundsUntil: [ (self readerSees: new) size = 200 ] limit: 60.
	self assert: rounds <= 60.
	network datagrams do: [ :each | self assert: each second <= 1200 ]
]
