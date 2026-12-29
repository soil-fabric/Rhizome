"
Which image on a machine a request is handed to, by how busy the images say they are.

One question, #endpointServing:onHost:excluding:, for a service and a machine; endpoints in the excluded collection are no candidates, and #endpointServing:onHost: excludes none. The answer is a candidate - 'address:port' -> its busy value - or nil.

- *On another machine,* the choice is power of two choices: two different candidates are drawn at random and the less busy of the two wins, the draw deciding a tie. Not the least busy of all: a value is a few seconds old, and every image choosing by it would pick the same one.
- *On this image's own machine,* the answer is nil - stay local - unless another image there is lighter than this one by at least #loadGap, in which case it is the least busy of those, one of them at random where several are equally light. Below the gap the difference is within what the values can tell apart. This image is never among the candidates; it is the one the others are held against.

Nil means 'nobody to hand it to', and what follows is the caller's: on its own machine that is the answer 'here', on another machine it is a machine nobody there was heard of lately.

Where this image is, and how busy it says it is, is read from discovery: its own endpoint for the service and the value it published under #busyKey. Nothing published counts as 0, which is also what a node that has measured nothing yet has: it keeps what it has.

#byLoad: false is the way it was before load was measured: on another machine any candidate at random, and on its own machine nil always.

The random source is anything that answers #next with a number from 0 up to but below 1, which a test replaces by one that says what it is to say. Rhizome names neither the service nor the machines; what they are called is the caller's.
"
Class {
	#name : 'RZLoadPlacement',
	#superclass : 'Object',
	#instVars : [
		'discovery',
		'loadGap',
		'freshness',
		'byLoad',
		'random'
	],
	#category : 'Rhizome-Discovery',
	#package : 'Rhizome-Discovery'
}

{ #category : 'instance creation' }
RZLoadPlacement class >> on: anRZDiscovery [
	^ self new
		  setDiscovery: anRZDiscovery;
		  yourself
]

{ #category : 'private' }
RZLoadPlacement >> anyOf: aCollection [
	^ aCollection at: (self drawFrom: aCollection size)
]

{ #category : 'accessing' }
RZLoadPlacement >> byLoad [
	^ byLoad
]

{ #category : 'accessing' }
RZLoadPlacement >> byLoad: aBoolean [
	"False chooses as before load was measured, see the class comment."

	byLoad := aBoolean
]

{ #category : 'private' }
RZLoadPlacement >> drawFrom: anInteger [
	"A number from 1 to anInteger."

	^ (random next * anInteger) truncated + 1
]

{ #category : 'accessing' }
RZLoadPlacement >> endpointServing: aServiceName onHost: aHostName [
	^ self endpointServing: aServiceName onHost: aHostName excluding: #(  )
]


{ #category : 'accessing' }
RZLoadPlacement >> endpointServing: aServiceName onHost: aHostName excluding: anEndpointCollection [
	"Among the images that named no pool."

	^ self
		  endpointServing: aServiceName
		  onHost: aHostName
		  inPool: nil
		  excluding: anEndpointCollection
]

{ #category : 'accessing' }
RZLoadPlacement >> endpointServing: aServiceName onHost: aHostName inPool: aPoolName excluding: anEndpointCollection [
	"The candidate chosen on that machine among the images of that pool -
	'address:port' -> busy value - or nil; see the class comment for what each
	means. An endpoint in anEndpointCollection is no candidate: one that just took
	no connection. Where this image is on that machine but serves another pool, it
	is not the one the others are held against: the choice is made as on another
	machine."

	| candidates ownEndpoint |
	candidates := (discovery
		               candidatesServing: aServiceName
		               onHost: aHostName
		               inPool: aPoolName
		               within: freshness) reject: [ :each |
		              anEndpointCollection includes: each key ].
	ownEndpoint := discovery
		               endpointOfService: aServiceName
		               on: discovery localMember.
	(ownEndpoint notNil and: [
		 (discovery hostOfEndpoint: ownEndpoint) = aHostName and: [
			 (discovery poolOf: discovery localMember) = aPoolName ] ]) ifTrue: [
		^ byLoad
			  ifTrue: [ self lighterAmong: candidates than: ownEndpoint ]
			  ifFalse: [ nil ] ].
	candidates ifEmpty: [ ^ nil ].
	^ byLoad
		  ifTrue: [ self lessBusyOfTwoAmong: candidates ]
		  ifFalse: [ self anyOf: candidates ]
]

{ #category : 'accessing' }
RZLoadPlacement >> freshness [
	"How recently a member must have been heard from to be a candidate."

	^ freshness
]

{ #category : 'accessing' }
RZLoadPlacement >> freshness: aDuration [
	freshness := aDuration
]

{ #category : 'initialization' }
RZLoadPlacement >> initialize [
	super initialize.
	loadGap := 3.
	freshness := 30 seconds.
	byLoad := true.
	random := Random new
]

{ #category : 'private' }
RZLoadPlacement >> lessBusyOfTwoAmong: aCollection [
	"Two different candidates drawn at random; the less busy wins, the first drawn
	where they are equal."

	| first second |
	first := self drawFrom: aCollection size.
	aCollection size = 1 ifTrue: [ ^ aCollection first ].
	second := self drawFrom: aCollection size - 1.
	second >= first ifTrue: [ second := second + 1 ].
	^ (aCollection at: second) value < (aCollection at: first) value
		  ifTrue: [ aCollection at: second ]
		  ifFalse: [ aCollection at: first ]
]

{ #category : 'private' }
RZLoadPlacement >> lighterAmong: aCollection than: ownEndpoint [
	"The least busy candidate that is not this image and is lighter than it by
	#loadGap or more, one of them at random where several are equally light; nil
	where there is none."

	| ownBusy lighter least |
	ownBusy := discovery
		           busyOf: discovery localMember
		           ifAbsent: [ 0 ].
	lighter := aCollection select: [ :each |
		           each key ~= ownEndpoint and: [
			           each value + loadGap <= ownBusy ] ].
	lighter ifEmpty: [ ^ nil ].
	least := (lighter collect: [ :each | each value ]) min.
	^ self anyOf: (lighter select: [ :each | each value = least ])
]

{ #category : 'accessing' }
RZLoadPlacement >> loadGap [
	"How much lighter another image on the same machine has to be to be handed a
	request instead of this one."

	^ loadGap
]

{ #category : 'accessing' }
RZLoadPlacement >> loadGap: aNumber [
	loadGap := aNumber
]

{ #category : 'accessing' }
RZLoadPlacement >> random [
	^ random
]

{ #category : 'accessing' }
RZLoadPlacement >> random: anObject [
	"Anything that answers #next with 0 <= x < 1."

	random := anObject
]

{ #category : 'initialization' }
RZLoadPlacement >> setDiscovery: anRZDiscovery [
	discovery := anRZDiscovery
]
