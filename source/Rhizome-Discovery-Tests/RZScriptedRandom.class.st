"
A random source that says what the test tells it to: the numbers 0 <= x < 1 it was given, in turn, and again from the start when they are used up. A number x chooses the element at index (x * size) truncated + 1.
"
Class {
	#name : 'RZScriptedRandom',
	#superclass : 'Object',
	#instVars : [
		'numbers',
		'position'
	],
	#category : 'Rhizome-Discovery-Tests',
	#package : 'Rhizome-Discovery-Tests'
}

{ #category : 'instance creation' }
RZScriptedRandom class >> answering: aCollection [
	^ self new
		  setNumbers: aCollection;
		  yourself
]

{ #category : 'accessing' }
RZScriptedRandom >> next [
	position := position \\ numbers size + 1.
	^ numbers at: position
]

{ #category : 'initialization' }
RZScriptedRandom >> setNumbers: aCollection [
	numbers := aCollection asArray.
	position := 0
]
