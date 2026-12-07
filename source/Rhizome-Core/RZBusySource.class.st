"
One thing an RZBusyMeter reads: a name, a block that reads it, and a block that says where it is full.

There are two kinds and no more. A *level* is its own value - the number of open databases. A *rate* is a counter that only grows - requests served, or the microseconds of processor time used - and what counts is how much it grew per second over the window. Either way the share is the value over the limit, held to 0..1.

The limit is a block, so that a setting changed while the image runs is read at the next window and nothing has to be built again. A read block that answers nil - the counter is not there, the VM does not count it - makes the source drop out of that window: no share, which is not the same as a share of 0. A rate that has no previous reading to grow from (it was nil, or this is the first window) drops out as well.
"
Class {
	#name : 'RZBusySource',
	#superclass : 'Object',
	#instVars : [
		'name',
		'isRate',
		'read',
		'limit',
		'previous',
		'share'
	],
	#category : 'Rhizome-Core',
	#package : 'Rhizome-Core'
}

{ #category : 'instance creation' }
RZBusySource class >> name: aSymbol isRate: aBoolean read: aReadBlock limit: aLimitBlock [
	^ self new
		  setName: aSymbol
		  isRate: aBoolean
		  read: aReadBlock
		  limit: aLimitBlock
]

{ #category : 'running' }
RZBusySource >> begin [
	"The reading the first window of a rate grows from."

	isRate ifTrue: [ previous := read value ]
]

{ #category : 'running' }
RZBusySource >> closeWindowOver: microseconds [
	"Read, and work out the share of the limit this window used: 0 to 1, or nil
	when the source drops out of it."

	| reading limitValue value |
	reading := read value.
	value := (reading notNil and: [ isRate not or: [ previous notNil ] ])
		         ifTrue: [
			         isRate
				         ifTrue: [
				         (reading - previous max: 0) * 1000000 / microseconds ]
				         ifFalse: [ reading ] ].
	previous := reading.
	limitValue := limit value.
	share := (value notNil and: [ limitValue notNil and: [ limitValue > 0 ] ])
		         ifTrue: [ (value / limitValue min: 1) max: 0 ].
	^ share
]

{ #category : 'accessing' }
RZBusySource >> name [
	^ name
]

{ #category : 'initialization' }
RZBusySource >> setName: aSymbol isRate: aBoolean read: aReadBlock limit: aLimitBlock [
	name := aSymbol.
	isRate := aBoolean.
	read := aReadBlock.
	limit := aLimitBlock
]

{ #category : 'accessing' }
RZBusySource >> share [
	"The share of the last window, 0 to 1, or nil."

	^ share
]
