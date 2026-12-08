"
Rendezvous (highest random weight) hashing over the host names of a cluster.

Every host gets a score for a key, the host with the highest score wins, the next one is second, and so on. Taking a host away only moves the keys that host won; the order of the others stays.

The ranking is total: equal scores are ordered by host name, ascending, and the order of the input list does not matter. The score itself is murmur3 (seed 0) of name , key - changing it reassigns every key.
"
Class {
	#name : 'RZRendezvousHashingStrategy',
	#superclass : 'Object',
	#instVars : [
		'cluster',
		'replicationFactor'
	],
	#category : 'Rhizome-Placement',
	#package : 'Rhizome-Placement'
}

{ #category : 'accessing' }
RZRendezvousHashingStrategy >> cluster: aRZCluster [ 
	cluster := aRZCluster 
]

{ #category : 'placement' }
RZRendezvousHashingStrategy >> hostNameForKey: aString [ 
	^ (self rankedHostNamesForKey: aString) first
]

{ #category : 'placement' }
RZRendezvousHashingStrategy >> hostNamesForKey: aString [ 
	^ self hostNamesForKey: aString replicationFactor: self replicationFactor
]

{ #category : 'placement' }
RZRendezvousHashingStrategy >> hostNamesForKey: aString replicationFactor: anInteger [ 
	"The first anInteger hosts of the ranking, or all of them where there are fewer.
	Prefix-stable: a larger factor only appends hosts, the ones before keep their place."
	| ranked |
	ranked := self rankedHostNamesForKey: aString.
	^ ranked first: (anInteger min: ranked size)
]

{ #category : 'initialization' }
RZRendezvousHashingStrategy >> initialize [ 
	super initialize.
	replicationFactor := 3
]

{ #category : 'placement' }
RZRendezvousHashingStrategy >> rankHostNames: aCollection forKey: aString [ 
	"All names, best score first; equal scores by name ascending. Needs no cluster."
	| scored |
	scored := aCollection collect: [ :name | 
		name -> (self scoreOf: name forKey: aString) ].
	^ (scored asArray sort: [ :a :b | 
		a value = b value
			ifTrue: [ a key <= b key ]
			ifFalse: [ a value > b value ] ]) collect: #key
]

{ #category : 'placement' }
RZRendezvousHashingStrategy >> rankedHostNamesForKey: aString [ 
	^ self rankHostNames: cluster hostNames forKey: aString
]

{ #category : 'accessing' }
RZRendezvousHashingStrategy >> replicationFactor [ 
	^ replicationFactor
]

{ #category : 'accessing' }
RZRendezvousHashingStrategy >> replicationFactor: anInteger [ 
	replicationFactor := anInteger
]

{ #category : 'placement' }
RZRendezvousHashingStrategy >> roleOf: aHostName forKey: aString among: aCollection replicationFactor: anInteger [ 
	"The role aHostName has for the key over those host names: rank 1 #primary, 2
	#secondary, 3 #tertiary, and nil for any host beyond the factor or not in the
	list. Pure: needs no cluster, like #rankHostNames:forKey:. The symbols are
	RZNode's (#roleAtRank:)."
	| rank |
	rank := (self rankHostNames: aCollection forKey: aString) indexOf: aHostName.
	(rank = 0 or: [ rank > anInteger ]) ifTrue: [ ^ nil ].
	^ RZNode roleAtRank: rank
]

{ #category : 'placement' }
RZRendezvousHashingStrategy >> scoreOf: aHostName forKey: aString [ 
	^ (NCHMurmur3 withSeed: 0) 
		hash: (aHostName , aString) asByteArray
]
