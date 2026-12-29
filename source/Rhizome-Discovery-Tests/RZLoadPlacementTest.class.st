"
Which image on a machine a request goes to, by the busy values the images published.

No sockets: members are put into the gossiper by hand, as an arriving delta would leave them, and seen at the time its clock says. This image is node1:3601, the others are on node1 or node2 at other ports.
"
Class {
	#name : 'RZLoadPlacementTest',
	#superclass : 'TestCase',
	#instVars : [
		'gossiper',
		'discovery',
		'placement',
		'port'
	],
	#category : 'Rhizome-Discovery-Tests',
	#package : 'Rhizome-Discovery-Tests'
}

{ #category : 'running' }
RZLoadPlacementTest >> member: aHostName busy: aNumber [
	"Another image on that machine, heard of just now."

	^ self member: aHostName busy: aNumber seenSecondsAgo: 0
]

{ #category : 'running' }
RZLoadPlacementTest >> member: aHostName busy: aNumber pool: aPoolName [
	"Another image on that machine that serves that pool, heard of just now."

	| endpoint |
	port := port + 1.
	endpoint := GossipEndpoint address: #[ 127 0 0 1 ] port: port.
	gossiper
		recordMember: endpoint
		values: {
				((RZNode serviceKeyFor: 'apptive-base') -> (aHostName , ':' , port asString)).
				(RZNode busyKey -> aNumber).
				(RZNode poolKey -> aPoolName) } asDictionary
		seenAt: gossiper clock now.
	^ aHostName , ':' , port asString
]

{ #category : 'running' }
RZLoadPlacementTest >> member: aHostName busy: aNumber seenSecondsAgo: seconds [
	"Another image on that machine, last heard of that long ago; its endpoint for
	the service is returned as it is published. A busy of nil publishes none."

	| endpoint values |
	port := port + 1.
	endpoint := GossipEndpoint address: #[ 127 0 0 1 ] port: port.
	values := Dictionary new.
	values
		at: (RZNode serviceKeyFor: 'apptive-base')
		put: aHostName , ':' , port asString.
	aNumber ifNotNil: [ values at: RZNode busyKey put: aNumber ].
	gossiper
		recordMember: endpoint
		values: values
		seenAt: gossiper clock now - seconds seconds.
	^ aHostName , ':' , port asString
]

{ #category : 'running' }
RZLoadPlacementTest >> ownBusy: aNumber [
	gossiper stateAt: RZNode busyKey put: aNumber
]

{ #category : 'running' }
RZLoadPlacementTest >> setUp [
	super setUp.
	port := 9001.
	gossiper := Gossiper new
		address: #[ 127 0 0 1 ];
		port: 9001;
		yourself.
	gossiper
		recordMember: gossiper localEndpoint
		values: Dictionary new
		seenAt: gossiper clock now.
	gossiper
		stateAt: (RZNode serviceKeyFor: 'apptive-base')
		put: 'node1:3601'.
	discovery := RZDiscovery on: gossiper.
	placement := RZLoadPlacement on: discovery
]

{ #category : 'tests' }
RZLoadPlacementTest >> testAnImageIsLighterOnlyByTheGapOrMore [

	self ownBusy: 8.
	self member: 'node1' busy: 6.
	self assert: (placement endpointServing: 'apptive-base' onHost: 'node1') isNil.
	self member: 'node1' busy: 5.
	self assert: (placement endpointServing: 'apptive-base' onHost: 'node1') value equals: 5
]

{ #category : 'tests' }
RZLoadPlacementTest >> testAnImageNotHeardOfLatelyIsNotAChoice [

	self member: 'node2' busy: 0 seenSecondsAgo: 31.
	self assert: (placement endpointServing: 'apptive-base' onHost: 'node2') isNil.
	self member: 'node2' busy: 9.
	self assert: (placement endpointServing: 'apptive-base' onHost: 'node2') value equals: 9
]

{ #category : 'tests' }
RZLoadPlacementTest >> testAnImageWithoutAValueCountsAsInTheMiddle [

	| endpoint |
	endpoint := self member: 'node2' busy: nil.
	self
		assert: (placement endpointServing: 'apptive-base' onHost: 'node2')
		equals: endpoint -> 5
]

{ #category : 'tests' }
RZLoadPlacementTest >> testAnotherMachinesImagesAreNotCandidates [

	self member: 'node2' busy: 0.
	self assert: (placement endpointServing: 'apptive-base' onHost: 'node3') isNil
]

{ #category : 'tests' }
RZLoadPlacementTest >> testNothingPublishedByThisImageCountsAsIdle [
	"So that an image that has measured nothing yet keeps what it has."

	self member: 'node1' busy: 0.
	self assert: (placement endpointServing: 'apptive-base' onHost: 'node1') isNil
]

{ #category : 'tests' }
RZLoadPlacementTest >> testOnItsOwnMachineAnImageOfAnotherPoolIsNotHeldAgainstThisOne [
	"This image serves no pool: for a pool it is not the one that stays local, and
	whichever image of the pool is here is chosen, lighter or not."

	| paid |
	self ownBusy: 0.
	paid := self member: 'node1' busy: 9 pool: 'paid'.
	self
		assert: (placement
				 endpointServing: 'apptive-base'
				 onHost: 'node1'
				 inPool: 'paid'
				 excluding: #(  )) key
		equals: paid
]

{ #category : 'tests' }
RZLoadPlacementTest >> testOnItsOwnMachineEqualLeastOnesAreToldApartByTheDraw [

	| first second |
	self ownBusy: 9.
	first := self member: 'node1' busy: 2.
	second := self member: 'node1' busy: 2.
	placement random: (RZScriptedRandom answering: #( 0.0 )).
	self
		assert: (placement endpointServing: 'apptive-base' onHost: 'node1') value
		equals: 2.
	placement random: (RZScriptedRandom answering: #( 0.99 )).
	self
		assert: ((Array with: first with: second) includes:
				 (placement endpointServing: 'apptive-base' onHost: 'node1') key)
]

{ #category : 'tests' }
RZLoadPlacementTest >> testOnItsOwnMachineItStaysLocalWhenNoneIsLighter [

	self ownBusy: 3.
	self member: 'node1' busy: 3.
	self member: 'node1' busy: 9.
	self assert: (placement endpointServing: 'apptive-base' onHost: 'node1') isNil
]

{ #category : 'tests' }
RZLoadPlacementTest >> testOnItsOwnMachineItsOwnPoolIsChosenAsBefore [
	| lighter |
	gossiper stateAt: RZNode poolKey put: 'paid'.
	self ownBusy: 8.
	self member: 'node1' busy: 0 pool: 'free'.
	self assert: (placement
			 endpointServing: 'apptive-base'
			 onHost: 'node1'
			 inPool: 'paid'
			 excluding: #(  )) isNil.
	lighter := self member: 'node1' busy: 2 pool: 'paid'.
	self
		assert: (placement
				 endpointServing: 'apptive-base'
				 onHost: 'node1'
				 inPool: 'paid'
				 excluding: #(  )) key
		equals: lighter
]

{ #category : 'tests' }
RZLoadPlacementTest >> testOnItsOwnMachineTheLeastBusyOfTheLighterOnesWins [

	| least |
	self ownBusy: 9.
	self member: 'node1' busy: 6.
	least := self member: 'node1' busy: 2.
	self member: 'node1' busy: 4.
	self member: 'node1' busy: 10.
	self
		assert: (placement endpointServing: 'apptive-base' onHost: 'node1')
		equals: least -> 2
]

{ #category : 'tests' }
RZLoadPlacementTest >> testOnItsOwnMachineThisImageIsNeverItsOwnChoice [
	"It is among the candidates, seen just now, and with no gap it is as light as
	itself - and still it is not an answer."

	placement loadGap: 0.
	self ownBusy: 9.
	self assert: (placement endpointServing: 'apptive-base' onHost: 'node1') isNil
]

{ #category : 'tests' }
RZLoadPlacementTest >> testOnlyImagesOfThePoolAreCandidates [
	| paid |
	self member: 'node2' busy: 0 pool: 'free'.
	self member: 'node2' busy: 0.
	paid := self member: 'node2' busy: 7 pool: 'paid'.
	self
		assert: (placement
				 endpointServing: 'apptive-base'
				 onHost: 'node2'
				 inPool: 'paid'
				 excluding: #(  )) key
		equals: paid.
	self assert: (placement
			 endpointServing: 'apptive-base'
			 onHost: 'node2'
			 inPool: 'enterprise'
			 excluding: #(  )) isNil
]

{ #category : 'tests' }
RZLoadPlacementTest >> testSwitchedOffItIsAnyImageElsewhereAndNobodyOnItsOwnMachine [

	| endpoint |
	placement byLoad: false.
	self ownBusy: 9.
	self member: 'node1' busy: 0.
	self assert: (placement endpointServing: 'apptive-base' onHost: 'node1') isNil.
	endpoint := self member: 'node2' busy: 9.
	self
		assert: (placement endpointServing: 'apptive-base' onHost: 'node2') key
		equals: endpoint
]

{ #category : 'tests' }
RZLoadPlacementTest >> testTheGapIsAParameter [

	self ownBusy: 5.
	self member: 'node1' busy: 4.
	self assert: (placement endpointServing: 'apptive-base' onHost: 'node1') isNil.
	placement loadGap: 1.
	self assert: (placement endpointServing: 'apptive-base' onHost: 'node1') value equals: 4
]

{ #category : 'tests' }
RZLoadPlacementTest >> testTheHeaviestOfThreeIsNeverChosenElsewhere [
	"Two are drawn, and the lighter of them wins: whichever pair is drawn, the
	heaviest loses - and it is not the least busy of all that is picked either."

	| heaviest answers |
	self member: 'node2' busy: 1.
	self member: 'node2' busy: 4.
	heaviest := self member: 'node2' busy: 9.
	answers := (1 to: 200) collect: [ :each |
		           (placement endpointServing: 'apptive-base' onHost: 'node2') key ].
	self deny: (answers includes: heaviest).
	self assert: answers asSet size equals: 2
]

{ #category : 'tests' }
RZLoadPlacementTest >> testTheLighterOfTwoDrawnWinsAndTheDrawDecidesATie [

	| light first second |
	light := self member: 'node2' busy: 2.
	self member: 'node2' busy: 7.
	0 to: 3 do: [ :each |
		placement random: (RZScriptedRandom answering: { each / 4. 0.5 }).
		self
			assert: (placement endpointServing: 'apptive-base' onHost: 'node2')
			equals: light -> 2 ].
	"equal ones: the first one drawn wins, so different draws give different answers"
	self member: 'node3' busy: 4.
	self member: 'node3' busy: 4.
	placement random: (RZScriptedRandom answering: #( 0.0 0.0 )).
	first := (placement endpointServing: 'apptive-base' onHost: 'node3') key.
	placement random: (RZScriptedRandom answering: #( 0.9 0.0 )).
	second := (placement endpointServing: 'apptive-base' onHost: 'node3') key.
	self deny: first = second
]

{ #category : 'tests' }
RZLoadPlacementTest >> testThereIsNobodyToChooseWhereNobodyWasHeardOf [

	self assert: (placement endpointServing: 'apptive-base' onHost: 'node2') isNil
]

{ #category : 'tests' }
RZLoadPlacementTest >> testWithoutAPoolOnlyImagesThatNamedNoneAreCandidates [
	| plain |
	self member: 'node2' busy: 0 pool: 'paid'.
	plain := self member: 'node2' busy: 7.
	self
		assert: (placement endpointServing: 'apptive-base' onHost: 'node2') key
		equals: plain
]
