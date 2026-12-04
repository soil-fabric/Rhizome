"
The placement ranking: total order, any number of hosts, stable when a loser leaves.
"
Class {
	#name : 'RZRendezvousHashingStrategyTest',
	#superclass : 'TestCase',
	#category : 'Rhizome-Tests',
	#package : 'Rhizome-Tests'
}

{ #category : 'private' }
RZRendezvousHashingStrategyTest >> clusterNamed: aCollection [ 
	^ RZCluster new
		buildHostsFromList: (aCollection collect: [ :each | each -> ('addr-' , each) ]);
		yourself
]

{ #category : 'private' }
RZRendezvousHashingStrategyTest >> names [
	^ #( 'host-a' 'host-b' 'host-c' 'host-d' 'host-e' )
]

{ #category : 'tests' }
RZRendezvousHashingStrategyTest >> testAllHostsAreRankedOnceEach [
	| ranked |
	ranked := RZRendezvousHashingStrategy new rankHostNames: self names forKey: 'db-1'.
	self assert: ranked size equals: self names size.
	self assert: ranked asSet size equals: self names size
]

{ #category : 'tests' }
RZRendezvousHashingStrategyTest >> testFactorLimitsHostNamesAndNeverExceedsHosts [
	| strategy |
	strategy := (self clusterNamed: self names) placementStrategy.
	self assert: (strategy hostNamesForKey: 'db-1') size equals: 3.
	strategy replicationFactor: 2.
	self assert: (strategy hostNamesForKey: 'db-1') size equals: 2.
	strategy replicationFactor: 9.
	self assert: (strategy hostNamesForKey: 'db-1') size equals: self names size.
	self assert: (strategy hostNamesForKey: 'db-1') equals: (strategy rankedHostNamesForKey: 'db-1')
]

{ #category : 'tests' }
RZRendezvousHashingStrategyTest >> testForcedTieIsOrderedByName [
	| strategy |
	strategy := RZConstantScoreRendezvousStrategy new.
	self
		assert: (strategy rankHostNames: #( 'b' 'c' 'a' ) forKey: 'db-1')
		equals: #( 'a' 'b' 'c' ).
	strategy replicationFactor: 2.
	self assert: (strategy rankHostNames: #( 'c' 'a' 'b' ) forKey: 'db-1') first equals: 'a'.
	self assert: strategy replicationFactor equals: 2
]

{ #category : 'tests' }
RZRendezvousHashingStrategyTest >> testInputOrderDoesNotMatter [
	| strategy |
	strategy := RZRendezvousHashingStrategy new.
	#( 'db-1' 'db-2' 'db-3' 'db-4' ) do: [ :key |
		self
			assert: (strategy rankHostNames: self names reverse forKey: key)
			equals: (strategy rankHostNames: self names forKey: key) ]
]

{ #category : 'tests' }
RZRendezvousHashingStrategyTest >> testOneHost [
	| cluster strategy |
	cluster := self clusterNamed: #( 'only' ).
	strategy := cluster placementStrategy.
	self assert: (strategy hostNameForKey: 'db-1') equals: 'only'.
	self assert: (strategy hostNamesForKey: 'db-1') asArray equals: #( 'only' )
]

{ #category : 'tests' }
RZRendezvousHashingStrategyTest >> testRemovingALoserKeepsTheWinner [
	| strategy |
	strategy := RZRendezvousHashingStrategy new.
	(1 to: 20) do: [ :i | | key ranked loser rest |
		key := 'db-' , i printString.
		ranked := strategy rankHostNames: self names forKey: key.
		loser := ranked last.
		rest := self names reject: [ :each | each = loser ].
		self
			assert: (strategy rankHostNames: rest forKey: key) first
			equals: ranked first ]
]

{ #category : 'tests' }
RZRendezvousHashingStrategyTest >> testScoreIsMurmur3OfNameAndKey [
	self
		assert: (RZRendezvousHashingStrategy new scoreOf: 'host-a' forKey: 'db-1')
		equals: ((NCHMurmur3 withSeed: 0) hash: ('host-a' , 'db-1') asByteArray)
]

{ #category : 'tests' }
RZRendezvousHashingStrategyTest >> testTwoHosts [
	| cluster strategy |
	cluster := self clusterNamed: #( 'one' 'two' ).
	strategy := cluster placementStrategy.
	self assert: (strategy hostNamesForKey: 'db-1') size equals: 2.
	self assert: (strategy hostNamesForKey: 'db-1') asSet size equals: 2.
	self assert: (strategy hostNamesForKey: 'db-1') first equals: (strategy hostNameForKey: 'db-1')
]
