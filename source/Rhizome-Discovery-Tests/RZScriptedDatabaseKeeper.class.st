"
A database keeper that holds the ids the test gave it, and nothing else. Stands in for whatever manages the databases of an image - in ApptiveGrid the database registry - and answers the one question Rhizome asks, #hasOpenDatabase:.
"
Class {
	#name : 'RZScriptedDatabaseKeeper',
	#superclass : 'Object',
	#instVars : [
		'ids'
	],
	#category : 'Rhizome-Discovery-Tests',
	#package : 'Rhizome-Discovery-Tests'
}

{ #category : 'instance creation' }
RZScriptedDatabaseKeeper class >> holding: aCollectionOfIds [
	^ self new
		  setIds: aCollectionOfIds;
		  yourself
]

{ #category : 'testing' }
RZScriptedDatabaseKeeper >> hasOpenDatabase: aDatabaseId [
	^ ids includes: aDatabaseId
]

{ #category : 'initialization' }
RZScriptedDatabaseKeeper >> setIds: aCollectionOfIds [
	ids := aCollectionOfIds asSet
]
