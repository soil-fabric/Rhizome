"
What a node does with the whole map of open databases it is handed on every call: what it writes into the gossip state, what it remembers of it, and what a reader makes of it. The tests ask through the reader and give the same answers for either protocol; what the node writes under which key is asked in the class of each protocol.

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
RZNodeSayingDatabasesTest >> gossipProtocolName [

	^ #legacy
]

{ #category : 'accessing' }
RZNodeSayingDatabasesTest >> keyOf: anId [
	"Where the node says that database: the map for the legacy protocol."

	^ RZNode openDatabasesKey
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
		            protocolName: self gossipProtocolName;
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
RZNodeSayingDatabasesTest >> testNoKeyOfTheOtherFormIsWritten [
	"The legacy protocol writes the map and no key under the prefix."

	self open: { 'aaa' -> #primary }.
	self assert: (gossiper stateAt: RZNode openDatabasesKey) keys asArray equals: #( 'aaa' ).
	self assertEmpty: (gossiper
			 valuesWithKeyPrefix: RZNode databasePrefix
			 atMember: gossiper localEndpoint)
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
