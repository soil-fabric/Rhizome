"
What a node answers to 'is this database open here?': what the keeper it was handed says, and not what it published through gossip.
"
Class {
	#name : 'RZNodeOpenDatabaseTest',
	#superclass : 'TestCase',
	#instVars : [
		'node'
	],
	#category : 'Rhizome-Discovery-Tests',
	#package : 'Rhizome-Discovery-Tests'
}

{ #category : 'running' }
RZNodeOpenDatabaseTest >> setUp [
	super setUp.
	node := RZNode new
]

{ #category : 'tests' }
RZNodeOpenDatabaseTest >> testTheGossipListIsNotTheAnswer [
	node openDatabases: (Dictionary newFrom: { 'db-1' -> #primary }).
	self deny: (node hasOpenDatabase: 'db-1').
	node databaseKeeper: (RZScriptedDatabaseKeeper holding: #(  )).
	self deny: (node hasOpenDatabase: 'db-1')
]

{ #category : 'tests' }
RZNodeOpenDatabaseTest >> testTheKeeperAnswers [
	| keeper |
	keeper := RZScriptedDatabaseKeeper holding: #( 'db-1' ).
	node databaseKeeper: keeper.
	self assert: node databaseKeeper identicalTo: keeper.
	self assert: (node hasOpenDatabase: 'db-1').
	self deny: (node hasOpenDatabase: 'db-2')
]

{ #category : 'tests' }
RZNodeOpenDatabaseTest >> testWithoutAKeeperNothingIsOpen [
	self assert: node databaseKeeper isNil.
	self deny: (node hasOpenDatabase: 'db-1')
]
