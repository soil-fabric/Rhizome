"
The answer to 'where does database X go?': handle it here, hand it to an image at an endpoint, or ask again later.

- #local: open it in this image (or it is open here already).
- #forward: hand the request to the image at #endpoint, an 'address:port' string - what discovery publishes for the service.
- #retry: nobody can take it right now. While all databases are on a shared disk any image can open one, so where none of the ranked machines has an image the database falls back to #local (reason #fallback). With separate disks the same case becomes #retry, because no other image can open the database. Today it is answered in one case, reason #pool: the database belongs to a pool this machine is not in, and none of the pool's ranked machines has an image.

The reason says why, in the caller's vocabulary for texts and counters: #open (already open here), #unplaced (no host list or own host name, so nothing is placed), #placement (a ranked machine takes it, see #rank), #load (it is this machine's turn and a clearly lighter image beside this one takes the request), #fallback (the machines ranked before have no image known: opened by this image, on this machine further down the ranking or because none of them had one).

#rankOneHost is the machine the database belongs on, nil where that was not worked out (#open, #unplaced). #rank is the place in the ranking of the machine the decision settled on, 1 for #rankOneHost, nil where none was. #busy is the busy value the chosen image published, set with every #forward.
"
Class {
	#name : 'RZRoutingDecision',
	#superclass : 'Object',
	#instVars : [
		'kind',
		'endpoint',
		'reason',
		'rankOneHost',
		'rank',
		'busy'
	],
	#category : 'Rhizome-Core',
	#package : 'Rhizome-Core'
}

{ #category : 'instance creation' }
RZRoutingDecision class >> forward: anEndpointString [
	^ self new kind: #forward; endpoint: anEndpointString; yourself
]

{ #category : 'instance creation' }
RZRoutingDecision class >> local [
	^ self new kind: #local; yourself
]

{ #category : 'instance creation' }
RZRoutingDecision class >> retry [
	^ self new kind: #retry; yourself
]

{ #category : 'accessing' }
RZRoutingDecision >> busy [
	^ busy
]

{ #category : 'accessing' }
RZRoutingDecision >> busy: aNumber [
	busy := aNumber
]

{ #category : 'accessing' }
RZRoutingDecision >> endpoint [
	^ endpoint
]

{ #category : 'accessing' }
RZRoutingDecision >> endpoint: anEndpointString [
	endpoint := anEndpointString
]

{ #category : 'testing' }
RZRoutingDecision >> isForward [
	^ kind = #forward
]

{ #category : 'testing' }
RZRoutingDecision >> isLocal [
	^ kind = #local
]

{ #category : 'testing' }
RZRoutingDecision >> isRetry [
	^ kind = #retry
]

{ #category : 'accessing' }
RZRoutingDecision >> kind [
	^ kind
]

{ #category : 'accessing' }
RZRoutingDecision >> kind: aSymbol [
	kind := aSymbol
]

{ #category : 'printing' }
RZRoutingDecision >> printOn: aStream [
	aStream << 'RZRoutingDecision(' << kind printString.
	endpoint ifNotNil: [ aStream << ' -> ' << endpoint printString ].
	reason ifNotNil: [ aStream << ', ' << reason printString ].
	aStream << ')'
]

{ #category : 'accessing' }
RZRoutingDecision >> rank [
	^ rank
]


{ #category : 'accessing' }
RZRoutingDecision >> rank: anInteger [
	rank := anInteger
]


{ #category : 'accessing' }
RZRoutingDecision >> rankOneHost [
	^ rankOneHost
]

{ #category : 'accessing' }
RZRoutingDecision >> rankOneHost: aHostName [
	rankOneHost := aHostName
]

{ #category : 'accessing' }
RZRoutingDecision >> reason [
	^ reason
]

{ #category : 'accessing' }
RZRoutingDecision >> reason: aSymbol [
	reason := aSymbol
]
