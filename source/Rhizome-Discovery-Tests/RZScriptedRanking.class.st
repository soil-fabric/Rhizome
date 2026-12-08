"
A ranking that says what the test tells it to: the names it was given, best first, kept to those asked about and in that order. The key is remembered in #lastKey, so a test can see that the decision asked for the database it was about.
"
Class {
	#name : 'RZScriptedRanking',
	#superclass : 'Object',
	#instVars : [
		'order',
		'lastKey'
	],
	#category : 'Rhizome-Discovery-Tests',
	#package : 'Rhizome-Discovery-Tests'
}

{ #category : 'instance creation' }
RZScriptedRanking class >> answering: aCollectionOfNames [
	^ self new
		  setOrder: aCollectionOfNames;
		  yourself
]

{ #category : 'accessing' }
RZScriptedRanking >> lastKey [
	^ lastKey
]

{ #category : 'accessing' }
RZScriptedRanking >> rankHostNames: aCollection forKey: aString [
	lastKey := aString.
	^ order select: [ :each | aCollection includes: each ]
]

{ #category : 'initialization' }
RZScriptedRanking >> setOrder: aCollectionOfNames [
	order := aCollectionOfNames asArray
]
