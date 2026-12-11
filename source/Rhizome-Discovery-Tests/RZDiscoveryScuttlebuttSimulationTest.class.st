"
RZDiscoverySimulationTest with gossipers that speak the scuttlebutt protocol: the same nodes, the same rounds, the same expectations, over the plain-data format.
"
Class {
	#name : 'RZDiscoveryScuttlebuttSimulationTest',
	#superclass : 'RZDiscoverySimulationTest',
	#category : 'Rhizome-Discovery-Tests',
	#package : 'Rhizome-Discovery-Tests'
}

{ #category : 'testing' }
RZDiscoveryScuttlebuttSimulationTest class >> shouldInheritSelectors [
	"The tests are those of the superclass, which is concrete."

	^ true
]

{ #category : 'accessing' }
RZDiscoveryScuttlebuttSimulationTest >> gossipProtocolName [

	^ #scuttlebutt
]
