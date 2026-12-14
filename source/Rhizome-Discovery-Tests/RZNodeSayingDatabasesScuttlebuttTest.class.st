"
RZNodeSayingDatabasesTest with a gossiper that speaks the scuttlebutt protocol, which can delete a key: one key per open database, the difference to what was said before, and never the map.
"
Class {
	#name : 'RZNodeSayingDatabasesScuttlebuttTest',
	#superclass : 'RZNodeSayingDatabasesTest',
	#category : 'Rhizome-Discovery-Tests',
	#package : 'Rhizome-Discovery-Tests'
}

{ #category : 'testing' }
RZNodeSayingDatabasesScuttlebuttTest class >> shouldInheritSelectors [
	"The tests are those of the superclass, which is concrete."

	^ true
]

{ #category : 'accessing' }
RZNodeSayingDatabasesScuttlebuttTest >> gossipProtocolName [

	^ #scuttlebutt
]

{ #category : 'accessing' }
RZNodeSayingDatabasesScuttlebuttTest >> keyOf: anId [

	^ RZNode databaseKeyFor: anId
]

{ #category : 'accessing' }
RZNodeSayingDatabasesScuttlebuttTest >> maxVersion [
	"How many things this node has said, as the versions of its own state count them."

	^ gossiper protocol table ownState maxVersion
]

{ #category : 'tests' }
RZNodeSayingDatabasesScuttlebuttTest >> testAFailedWriteOfOneKeyLeavesTheOthersSaidAndNothingTwice [

	gossiper failOnceAt: (self keyOf: 'bbb').
	self
		should: [ self open: { 'aaa' -> #primary. 'bbb' -> #primary. 'ccc' -> #primary } ]
		raise: Error.
	self open: { 'aaa' -> #primary. 'bbb' -> #primary. 'ccc' -> #primary }.
	self assert: self publishedByTheNode size equals: 3.
	self assert: self maxVersion equals: 3
]

{ #category : 'tests' }
RZNodeSayingDatabasesScuttlebuttTest >> testAPromotionIsOneValueWithOneVersion [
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
RZNodeSayingDatabasesScuttlebuttTest >> testNoKeyOfTheOtherFormIsWritten [
	"A node that can delete writes one key per database and never the map."

	self open: { 'aaa' -> #primary. 'bbb' -> #secondary }.
	self
		assert: (gossiper
				 valueOfKey: RZNode openDatabasesKey
				 atMember: gossiper localEndpoint
				 ifAbsent: [ #none ])
		equals: #none.
	self
		assert: (gossiper
				 valuesWithKeyPrefix: RZNode databasePrefix
				 atMember: gossiper localEndpoint) keys asSet
		equals: (Set withAll: { 'database.aaa'. 'database.bbb' }).
	self open: {  }.
	self
		assert: (gossiper
				 valueOfKey: RZNode openDatabasesKey
				 atMember: gossiper localEndpoint
				 ifAbsent: [ #none ])
		equals: #none
]

{ #category : 'tests' }
RZNodeSayingDatabasesScuttlebuttTest >> testOnlyTheDifferenceIsWritten [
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
