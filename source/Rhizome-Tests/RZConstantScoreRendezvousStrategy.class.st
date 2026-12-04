"
Test double: every host scores the same, so only the tie-break decides the order.
"
Class {
	#name : 'RZConstantScoreRendezvousStrategy',
	#superclass : 'RZRendezvousHashingStrategy',
	#category : 'Rhizome-Tests',
	#package : 'Rhizome-Tests'
}

{ #category : 'placement' }
RZConstantScoreRendezvousStrategy >> scoreOf: aHostName forKey: aString [ 
	^ 1
]
