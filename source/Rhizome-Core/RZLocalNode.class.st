Class {
	#name : 'RZLocalNode',
	#superclass : 'RZNode',
	#instVars : [
		'server'
	],
	#category : 'Rhizome-Core-Objects',
	#package : 'Rhizome-Core',
	#tag : 'Objects'
}

{ #category : 'testing' }
RZLocalNode >> isLocal [ 
	^ true
]

{ #category : 'testing' }
RZLocalNode >> isLocalNode [
	^ true
]

{ #category : 'accessing' }
RZLocalNode >> server [
	^ server ifNil: [ 
		server := self cluster network newRestServer
			node: self; 
			yourself ]
]
