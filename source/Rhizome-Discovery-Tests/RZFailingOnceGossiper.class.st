"
A gossiper whose write fails once, for the key it was told to fail at: the entry that does not fit a datagram, or the state that is not ready, as far as the node can tell.
"
Class {
	#name : 'RZFailingOnceGossiper',
	#superclass : 'Gossiper',
	#instVars : [
		'failingKey'
	],
	#category : 'Rhizome-Discovery-Tests',
	#package : 'Rhizome-Discovery-Tests'
}

{ #category : 'private' }
RZFailingOnceGossiper >> failIfArmedFor: aKey [

	failingKey = aKey ifTrue: [
		failingKey := nil.
		self error: 'the write of ' , aKey printString , ' failed' ]
]

{ #category : 'accessing' }
RZFailingOnceGossiper >> failOnceAt: aKey [
	"The next write or deletion of that key fails; the one after it does not."

	failingKey := aKey
]

{ #category : 'accessing' }
RZFailingOnceGossiper >> removeStateAt: aKey [

	self failIfArmedFor: aKey.
	^ super removeStateAt: aKey
]

{ #category : 'accessing' }
RZFailingOnceGossiper >> stateAt: aKey put: aValue [

	self failIfArmedFor: aKey.
	^ super stateAt: aKey put: aValue
]
