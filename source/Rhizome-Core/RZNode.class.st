Class {
	#name : 'RZNode',
	#superclass : 'Object',
	#instVars : [
		'port',
		'host',
		'services',
		'openDatabases',
		'databaseKeeper',
		'gossiper'
	],
	#category : 'Rhizome-Core-Objects',
	#package : 'Rhizome-Core',
	#tag : 'Objects'
}

{ #category : 'accessing' }
RZNode class >> port: anInteger [ 
	^ self new 
		port: anInteger 
]

{ #category : 'roles' }
RZNode class >> primaryRole [
	"The role of the host ranked first for a database."

	^ #primary
]

{ #category : 'roles' }
RZNode class >> roleAtRank: anInteger [
	"The role a host has for a database by its rank - 1 primary, 2 secondary, 3
	tertiary - and nil beyond. Ranks are what rendezvous hashing gives; whether a
	host actually plays the role is what #openDatabases says."

	anInteger = 1 ifTrue: [ ^ self primaryRole ].
	anInteger = 2 ifTrue: [ ^ self secondaryRole ].
	anInteger = 3 ifTrue: [ ^ self tertiaryRole ].
	^ nil
]

{ #category : 'roles' }
RZNode class >> secondaryRole [
	^ #secondary
]

{ #category : 'roles' }
RZNode class >> tertiaryRole [
	^ #tertiary
]

{ #category : 'accessing' }
RZNode >> address [
	^ host address
]

{ #category : 'public - layout' }
RZNode >> cluster [
	^ host cluster 
]

{ #category : 'accessing' }
RZNode >> databaseKeeper [
	^ databaseKeeper
]

{ #category : 'accessing' }
RZNode >> databaseKeeper: anObject [
	"Whatever manages the databases of this image and answers #hasOpenDatabase:,
	or nil. The node manages none itself; it is handed the one that does."

	databaseKeeper := anObject
]

{ #category : 'as yet unclassified' }
RZNode >> handlesKey: aString [ 
	^ (host resolveHostForKey: aString) == host
		and: [ (host resolveNodeForKey: aString) == self ]
]

{ #category : 'testing' }
RZNode >> hasOpenDatabase: aDatabaseId [
	"Asked of the one that really holds the databases, not of #openDatabases: that
	is what is published through gossip, entered after a database was opened, and
	so it lags behind. A decision about this image is taken where the databases
	are. Without a keeper nothing is known to be open."

	^ databaseKeeper
		  ifNil: [ false ]
		  ifNotNil: [ :keeper | keeper hasOpenDatabase: aDatabaseId ]
]

{ #category : 'accessing' }
RZNode >> host [
	^ host
]

{ #category : 'accessing' }
RZNode >> host: aRZHost [ 
	host := aRZHost 
]

{ #category : 'testing' }
RZNode >> isLocalHost [
	^ host isLocal
]

{ #category : 'testing' }
RZNode >> isLocalNode [
	self subclassResponsibility 
]

{ #category : 'accessing' }
RZNode >> openDatabases [
	"Which databases this node holds open and in which role, as it last said, as
	id -> role. Kept here for the same reason #services is: what a node is and does
	belongs to the node, and what gossip makes of it belongs to the discovery."

	^ openDatabases ifNil: [ openDatabases := Dictionary new ]
]

{ #category : 'accessing' }
RZNode >> openDatabases: aDictionaryOfIdsAndRoles [
	openDatabases := aDictionaryOfIdsAndRoles
]

{ #category : 'accessing' }
RZNode >> port [
	^ port
]

{ #category : 'accessing' }
RZNode >> port: anInteger [ 
	port := anInteger
]

{ #category : 'printing' }
RZNode >> printOn: aStream [ 
	aStream << 'port: ' << port asString.
	aStream << ', '.
	host printOn: aStream
]

{ #category : 'as yet unclassified' }
RZNode >> targetNodeFor: aString [ 
	^ (self handlesKey: aString)
		ifTrue: [ self ]
		ifFalse: [ (host resolveHostForKey: aString) resolveNodeForKey: aString  ] 
]

{ #category : 'accessing' }
RZNode >> offers: aServiceName at: anEndpoint [
	"This node serves that, and it is reachable there. One endpoint per service, so
	two services of one node may share an address or not - whether they do is a
	question for the deployment and not for the protocol.

	The name is the name the rest of the system already uses for a component -
	'apptive-base', 'apptive-account' - plus what Rhizome serves itself."

	self services at: aServiceName put: anEndpoint
]

{ #category : 'accessing' }
RZNode >> services [
	"What this node offers, as name -> endpoint. Empty is a real answer: a node that
	serves nothing still takes part, hears everybody and is heard."

	^ services ifNil: [ services := Dictionary new ]
]
