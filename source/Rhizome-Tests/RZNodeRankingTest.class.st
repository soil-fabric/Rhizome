"
The ranking a node starts with. It lives here and not beside the other node tests because it is the one thing in them that needs Rhizome-Placement: the model names no hash, and the node gets rendezvous hashing from an extension of that package.
"
Class {
	#name : 'RZNodeRankingTest',
	#superclass : 'TestCase',
	#category : 'Rhizome-Tests',
	#package : 'Rhizome-Tests'
}

{ #category : 'tests' }
RZNodeRankingTest >> testANodeRanksByRendezvousHashingUnlessTold [

	| node names |
	node := RZNode new.
	node hostNames: #( 'node1' 'node2' 'node3' ).
	self assert: node ranking class equals: RZRendezvousHashingStrategy.
	names := RZRendezvousHashingStrategy new
		         rankHostNames: node hostNames
		         forKey: 'db-1'.
	self assert: (node rankedHostsForKey: 'db-1') equals: names.
	self assert: (node primaryHostForKey: 'db-1') equals: names first
]
