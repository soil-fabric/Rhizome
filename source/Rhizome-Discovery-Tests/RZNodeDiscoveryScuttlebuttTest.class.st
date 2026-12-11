"
RZNodeDiscoveryTest with a gossiper that speaks the scuttlebutt protocol. What the node writes into the gossip state has to be plain data there: this is the check that it is.
"
Class {
	#name : 'RZNodeDiscoveryScuttlebuttTest',
	#superclass : 'RZNodeDiscoveryTest',
	#category : 'Rhizome-Discovery-Tests',
	#package : 'Rhizome-Discovery-Tests'
}

{ #category : 'testing' }
RZNodeDiscoveryScuttlebuttTest class >> shouldInheritSelectors [
	"The tests are those of the superclass, which is concrete."

	^ true
]

{ #category : 'accessing' }
RZNodeDiscoveryScuttlebuttTest >> gossipProtocolName [

	^ #scuttlebutt
]
