"
What a node does with the whole map of open databases it is handed on every call: what it writes into the gossip state, what it remembers of it, and what a reader makes of it. It writes one key per open database, and only the difference to what was said before.

No sockets, nothing started. The gossiper is one whose write can be made to fail once.
"
Class {
	#name : 'RZNodeSayingDatabasesTest',
	#superclass : 'TestCase',
	#instVars : [
		'node',
		'gossiper'
	],
	#category : 'Rhizome-Discovery-Tests',
	#package : 'Rhizome-Discovery-Tests'
}

{ #category : 'accessing' }
RZNodeSayingDatabasesTest >> keyOf: anId [

	^ RZNode databaseKeyFor: anId
]

{ #category : 'accessing' }
RZNodeSayingDatabasesTest >> maxVersion [
	"How many things this node has said, as the versions of its own state count them."

	^ gossiper table ownState maxVersion
]

{ #category : 'running' }
RZNodeSayingDatabasesTest >> open: aCollectionOfAssociations [

	node hasOpenDatabases: (Dictionary newFrom: aCollectionOfAssociations)
]

{ #category : 'running' }
RZNodeSayingDatabasesTest >> publishedByTheNode [
	"What a reader makes of this node."

	^ node discovery openDatabasesOf: node gossipEndpoint
]

{ #category : 'running' }
RZNodeSayingDatabasesTest >> setUp [
	super setUp.
	node := RZLocalNode port: 4850.
	(RZLocalHost name: #node1 address: '127.0.0.1') addNode: node.
	gossiper := RZFailingOnceGossiper new
		            port: 9001;
		            yourself.
	node gossiper: gossiper.
	gossiper
		recordMember: gossiper localEndpoint
		values: Dictionary new
		seenAt: nil
]

{ #category : 'tests' }
RZNodeSayingDatabasesTest >> testAFailedRemovalIsMadeUpOnTheNextCall [

	self open: { 'aaa' -> #primary. 'bbb' -> #primary }.
	gossiper failOnceAt: (self keyOf: 'bbb').
	self should: [ self open: { 'aaa' -> #primary } ] raise: Error.
	self open: { 'aaa' -> #primary }.
	self
		assert: self publishedByTheNode
		equals: (Dictionary newFrom: { 'aaa' -> #primary })
]

{ #category : 'tests' }
RZNodeSayingDatabasesTest >> testAFailedWriteIsMadeUpOnTheNextCall [
	"The node remembers what it said once it is said, and not before: a write that
	fails is not taken as made."

	gossiper failOnceAt: (self keyOf: 'aaa').
	self should: [ self open: { 'aaa' -> #primary } ] raise: Error.
	self open: { 'aaa' -> #primary }.
	self
		assert: self publishedByTheNode
		equals: (Dictionary newFrom: { 'aaa' -> #primary }).
	self assert: (node discovery holdsDatabase: 'aaa' on: node gossipEndpoint)
]

{ #category : 'tests' }
RZNodeSayingDatabasesTest >> testAFailedWriteOfOneKeyLeavesTheOthersSaidAndNothingTwice [

	gossiper failOnceAt: (self keyOf: 'bbb').
	self
		should: [ self open: { 'aaa' -> #primary. 'bbb' -> #primary. 'ccc' -> #primary } ]
		raise: Error.
	self open: { 'aaa' -> #primary. 'bbb' -> #primary. 'ccc' -> #primary }.
	self assert: self publishedByTheNode size equals: 3.
	self assert: self maxVersion equals: 3
]

{ #category : 'tests' }
RZNodeSayingDatabasesTest >> testAPromotionIsOneValueWithOneVersion [
	"One key per database, so that the entry changes its role in a single value
	with a single version: no reader sees the database in two roles or in none."

	| version |
	self open: { 'aaa' -> #secondary }.
	version := gossiper
		           versionOfKey: (self keyOf: 'aaa')
		           atMember: gossiper localEndpoint.
	self open: { 'aaa' -> #primary }.
	self
		assert: (gossiper
				 versionOfKey: (self keyOf: 'aaa')
				 atMember: gossiper localEndpoint)
		equals: version + 1.
	self assert: (node discovery roleOf: 'aaa' on: node gossipEndpoint) equals: #primary
]

{ #category : 'tests' }
RZNodeSayingDatabasesTest >> testOnlyTheDifferenceIsWritten [
	"Two open: two versions. A third: one more. A change of role: one more. One
	closed: one more, the deletion. The same again, however often: none."

	self open: { 'aaa' -> #primary. 'bbb' -> #primary }.
	self assert: self maxVersion equals: 2.
	self open: { 'aaa' -> #primary. 'bbb' -> #primary }.
	self open: { 'aaa' -> #primary. 'bbb' -> #primary. 'ccc' -> #primary }.
	self assert: self maxVersion equals: 3.
	self open: { 'aaa' -> #secondary. 'bbb' -> #primary. 'ccc' -> #primary }.
	self assert: self maxVersion equals: 4.
	self open: { 'aaa' -> #secondary. 'ccc' -> #primary }.
	self assert: self maxVersion equals: 5.
	self open: { 'aaa' -> #secondary. 'ccc' -> #primary }.
	self assert: self maxVersion equals: 5
]

{ #category : 'tests' }
RZNodeSayingDatabasesTest >> testOpeningClosingAndAChangeOfRoleAreReadBack [

	self open: { 'aaa' -> #secondary. 'bbb' -> #primary }.
	self
		assert: self publishedByTheNode
		equals: (Dictionary newFrom: { 'aaa' -> #secondary. 'bbb' -> #primary }).
	self open: { 'aaa' -> #primary. 'bbb' -> #primary. 'ccc' -> #secondary }.
	self
		assert: self publishedByTheNode
		equals: (Dictionary newFrom: {
					 'aaa' -> #primary.
					 'bbb' -> #primary.
					 'ccc' -> #secondary }).
	self open: { 'ccc' -> #secondary }.
	self
		assert: self publishedByTheNode
		equals: (Dictionary newFrom: { 'ccc' -> #secondary }).
	self assert: (node discovery roleOf: 'ccc' on: node gossipEndpoint) equals: #secondary.
	self deny: (node discovery holdsDatabase: 'aaa' on: node gossipEndpoint).
	self open: {  }.
	self assertEmpty: self publishedByTheNode
]
