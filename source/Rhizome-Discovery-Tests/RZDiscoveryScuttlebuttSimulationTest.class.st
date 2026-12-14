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

{ #category : 'tests' }
RZDiscoveryScuttlebuttSimulationTest >> testAWithdrawnServiceIsGoneAtTheOthersOverTheWire [

	| before |
	self at: 100 do: [
		before := (self node: #node2) servicesOfMember: (self node: #node1) gossipEndpoint.
		(self node: #node1) withdraws: #base ].
	self runSimulationFor: 300.
	self assert: before keys asArray equals: #( 'base' ).
	#( #node2 #node3 ) do: [ :each |
		self
			assertEmpty: ((self node: each) servicesOfMember: (self node: #node1) gossipEndpoint) ].
	self assertEmpty: (self node: #node1) services
]

{ #category : 'tests' }
RZDiscoveryScuttlebuttSimulationTest >> testTheRoleComesBackAsTheSymbolAfterAnEncodedDatagram [
	"The role is the Symbol #primary, and no datagram had carried a Symbol before:
	it is encoded by DevsGossiper, travels as bytes, is decoded and applied at the
	other gossiper. What the reader gets back is a Symbol, and it is equal to
	RZNode primaryRole whichever side of the comparison it stands on, so the role
	travels as it is and the reader does not compare Strings."

	| role |
	(self node: #node1) gossiper
		stateAt: (RZNode databaseKeyFor: 'aaa')
		put: RZNode primaryRole.
	self runSimulationFor: 200.
	role := (self node: #node2) discovery
		        roleOf: 'aaa'
		        on: (self node: #node1) gossipEndpoint.
	self assert: role isSymbol.
	self assert: role equals: RZNode primaryRole.
	self assert: RZNode primaryRole equals: role.
	self assert: role == RZNode primaryRole
]
