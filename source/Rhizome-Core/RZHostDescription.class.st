"
One machine of the deployment, as the host list describes it: its #name, the #pool it belongs to, and whatever else the deployment said about it.

A machine is in exactly one pool, and every image on it with it. No pool - nil - is a pool like any other: the one of the machines that name none, so a host list without pools is one pool.

#from: reads an entry of a configuration: a dictionary with 'name' and, where there is one, 'pool', or a bare name, which is a machine that names no pool. What else the dictionary holds is kept in #properties and read by whoever knows the key; the description itself knows name and pool only.
"
Class {
	#name : 'RZHostDescription',
	#superclass : 'Object',
	#instVars : [
		'name',
		'pool',
		'properties'
	],
	#category : 'Rhizome-Core',
	#package : 'Rhizome-Core'
}

{ #category : 'instance creation' }
RZHostDescription class >> from: anObject [
	"An entry of a host list: a description is taken as it is, a string is the name
	of a machine without a pool, and anything else is read as a dictionary."

	(anObject isKindOf: self) ifTrue: [ ^ anObject ].
	anObject isString ifTrue: [ ^ self name: anObject ].
	^ self new
		  setProperties: anObject;
		  yourself
]

{ #category : 'instance creation' }
RZHostDescription class >> name: aString [
	^ self name: aString pool: nil
]

{ #category : 'instance creation' }
RZHostDescription class >> name: aString pool: aPoolName [
	^ self new
		  setName: aString pool: aPoolName;
		  yourself
]

{ #category : 'accessing' }
RZHostDescription >> name [
	^ name
]

{ #category : 'accessing' }
RZHostDescription >> pool [
	"The pool this machine belongs to, or nil where it names none."

	^ pool
]

{ #category : 'printing' }
RZHostDescription >> printOn: aStream [
	super printOn: aStream.
	aStream << '(' << name asString.
	pool ifNotNil: [ aStream << ' in ' << pool ].
	aStream << ')'
]

{ #category : 'accessing' }
RZHostDescription >> properties [
	"What the deployment said about this machine beyond name and pool, key ->
	value; empty where it said nothing."

	^ properties ifNil: [ properties := Dictionary new ]
]

{ #category : 'initialization' }
RZHostDescription >> setName: aString pool: aPoolName [
	| trimmedPool |
	name := aString asString trimBoth.
	name ifEmpty: [ ^ self error: 'a host needs a name' ].
	trimmedPool := aPoolName ifNotNil: [ aPoolName asString trimBoth ].
	pool := (trimmedPool isNil or: [ trimmedPool isEmpty ])
		        ifTrue: [ nil ]
		        ifFalse: [ trimmedPool ]
]

{ #category : 'initialization' }
RZHostDescription >> setProperties: aDictionary [
	self
		setName: (aDictionary
				 at: 'name'
				 ifAbsent: [ ^ self error: 'a host needs a name' ])
		pool: (aDictionary at: 'pool' ifAbsent: [ nil ]).
	aDictionary keysAndValuesDo: [ :key :value |
		(#( 'name' 'pool' ) includes: key) ifFalse: [
			self properties at: key put: value ] ]
]
