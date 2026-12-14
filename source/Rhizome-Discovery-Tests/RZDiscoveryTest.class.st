"
Covers what RZDiscovery answers about membership, about which services each member says it offers and where, and about which databases each member holds open.

No sockets: endpoints are put into the gossiper by hand, exactly as an arriving delta would leave them. What is checked is the answer, not that it travelled.
"
Class {
	#name : 'RZDiscoveryTest',
	#superclass : 'TestCase',
	#instVars : [
		'gossiper',
		'discovery'
	],
	#category : 'Rhizome-Discovery-Tests',
	#package : 'Rhizome-Discovery-Tests'
}

{ #category : 'running' }
RZDiscoveryTest >> member: anEndpoint offers: aServiceName [
	"An endpoint this image has heard from, having announced a service - which is
	what a delta leaves behind. The endpoint it serves it at is written as the
	deployment would write it, and is deliberately not the gossip endpoint."

	gossiper
		recordMember: anEndpoint
		values: { (RZNode serviceKeyFor: aServiceName) -> '10.10.0.1:3601' } asDictionary
		seenAt: nil.
	^ anEndpoint
]

{ #category : 'running' }
RZDiscoveryTest >> member: anEndpoint hasOpen: aDictionaryOfIdsAndRoles [

	gossiper
		recordMember: anEndpoint
		values: { RZNode openDatabasesKey -> aDictionaryOfIdsAndRoles } asDictionary
		seenAt: nil.
	^ anEndpoint
]

{ #category : 'running' }
RZDiscoveryTest >> member: anEndpoint hasKeys: aDictionaryOfIdsAndRoles [
	"What a member whose gossiper can delete a key puts on the air: one key per
	open database, the role as the value."

	| values |
	values := Dictionary new.
	aDictionaryOfIdsAndRoles keysAndValuesDo: [ :id :role |
		values at: (RZNode databaseKeyFor: id) put: role ].
	gossiper recordMember: anEndpoint values: values seenAt: nil.
	^ anEndpoint
]

{ #category : 'running' }
RZDiscoveryTest >> member: anEndpoint publishedTheOldList: aCollectionOfIds [
	"What an image from before the role puts on the air: a plain list."

	gossiper
		recordMember: anEndpoint
		values: { RZNode openDatabasesKey -> aCollectionOfIds asArray } asDictionary
		seenAt: nil.
	^ anEndpoint
]

{ #category : 'running' }
RZDiscoveryTest >> otherOn: aPort [
	^ GossipEndpoint address: #[ 127 0 0 1 ] port: aPort
]

{ #category : 'running' }
RZDiscoveryTest >> setUp [
	super setUp.
	gossiper := Gossiper new
		address: #[127 0 0 1];
		port: 9001;
		seedNodes: { GossipEndpoint address: #[127 0 0 1] port: 9002 };
		yourself.
	"A gossiper registers its own endpoint state the first time it does anything -
	gossip, stateAt:put: and friends all go through it. Without that first touch it
	knows nobody at all, not even itself."
	gossiper
		recordMember: gossiper localEndpoint
		values: Dictionary new
		seenAt: nil.
	discovery := RZDiscovery on: gossiper
]

{ #category : 'tests' }
RZDiscoveryTest >> testAMemberThatSaidNothingOffersNothing [
	"Heard from, but silent about its kind. Different from never heard of, and both
	answer nil - the distinction that matters is #includesMember:."

	| other |
	other := self otherOn: 9002.
	gossiper recordMember: other values: Dictionary new seenAt: nil.
	self assert: (discovery includesMember: other).
	self assertEmpty: (discovery servicesOf: other)
]

{ #category : 'tests' }
RZDiscoveryTest >> testAnUnknownMemberOffersNothing [
	self assertEmpty: (discovery servicesOf: (self otherOn: 9999))
]

{ #category : 'tests' }
RZDiscoveryTest >> testCandidatesAreTheFreshMembersOnThatMachineWithTheirBusyValues [

	| near stale silent elsewhere |
	near := self otherOn: 9002.
	stale := self otherOn: 9003.
	silent := self otherOn: 9004. "no value published"
	elsewhere := self otherOn: 9005.
	{ near. stale. silent. elsewhere } do: [ :each |
		self member: each offers: 'apptive-base'.
		gossiper
			recordMember: each
			values: Dictionary new
			seenAt: gossiper clock now ].
	gossiper
		recordMember: stale
		values: Dictionary new
		seenAt: gossiper clock now - 40 seconds.
	gossiper
		recordMember: near
		values: { RZNode busyKey -> 2 } asDictionary
		seenAt: gossiper clock now.
	gossiper
		recordMember: elsewhere
		values: { (RZNode serviceKeyFor: 'apptive-base') -> '10.10.0.2:3601' } asDictionary
		seenAt: gossiper clock now.
	self
		assert: (discovery
				 candidatesServing: 'apptive-base'
				 onHost: '10.10.0.1'
				 within: 30 seconds) asSet
		equals: { '10.10.0.1:3601' -> 2. '10.10.0.1:3601' -> 5 } asSet.
	self
		assert: (discovery
				 candidatesServing: 'apptive-base'
				 onHost: '10.10.0.2'
				 within: 30 seconds)
		equals: { '10.10.0.2:3601' -> 5 }.
	self assertEmpty: (discovery
			 candidatesServing: 'other'
			 onHost: '10.10.0.1'
			 within: 30 seconds)
]

{ #category : 'tests' }
RZDiscoveryTest >> testKnowsItsOwnEndpointAsAMember [
	self assert: (discovery includesMember: discovery localMember).
	self assert: discovery size equals: 1
]

{ #category : 'tests' }
RZDiscoveryTest >> testLearnedEndpointBecomesAMember [
	| other |
	other := GossipEndpoint address: #[127 0 0 1] port: 9002.
	self deny: (discovery includesMember: other).
	gossiper recordMember: other values: Dictionary new seenAt: nil.
	self assert: (discovery includesMember: other).
	self assert: discovery size equals: 2
]

{ #category : 'tests' }
RZDiscoveryTest >> testMembersAreGossipEndpoints [
	self assert: (discovery members allSatisfy: [ :each | each isKindOf: GossipEndpoint ])
]

{ #category : 'tests' }
RZDiscoveryTest >> testAServiceNobodyOffersHasNoMembers [
	"The answer during the first seconds of an image's life, and the one a caller
	has to be able to live with - it is why the gossip discovery falls back."

	self member: (self otherOn: 9002) offers: 'apptive-base'.
	self assertEmpty: (discovery membersOffering: 'apptive-metabase')
]

{ #category : 'tests' }
RZDiscoveryTest >> testMembersOfferingFindsEveryOneThatDoes [
	| base1 base2 |
	base1 := self member: (self otherOn: 9002) offers: 'apptive-base'.
	base2 := self member: (self otherOn: 9003) offers: 'apptive-base'.
	self member: (self otherOn: 9004) offers: 'apptive-metabase'.
	self
		assertCollection: (discovery membersOffering: 'apptive-base')
		hasSameElements: { base1. base2 }
]

{ #category : 'tests' }
RZDiscoveryTest >> testMembersOfferingIncludesTheLocalOne [
	"An image is a member of its own cluster, and of its own kind. Whether asking
	for a kind you are yourself is sensible is the caller's question, not this one's."

	gossiper stateAt: (RZNode serviceKeyFor: 'apptive-base') put: '10.10.0.1:3601'.
	self assert: ((discovery membersOffering: 'apptive-base') includes:
			 discovery localMember)
]

{ #category : 'tests' }
RZDiscoveryTest >> testTheEndpointOfAServiceIsWhereItSaidItIs [
	| other |
	other := self member: (self otherOn: 9002) offers: 'apptive-metabase'.
	self
		assert: (discovery endpointOfService: 'apptive-metabase' on: other)
		equals: '10.10.0.1:3601'
]

{ #category : 'tests' }
RZDiscoveryTest >> testAKeyAndTheMapOfOneMemberAreUnited [
	"A member writes one form only, but a reader that sees both loses nothing, and
	the key wins for the database it names."

	| other |
	other := self otherOn: 9002.
	gossiper
		recordMember: other
		values: { RZNode openDatabasesKey -> (Dictionary newFrom: {
					         ('aaa' -> #secondary).
					         ('bbb' -> #primary) }).
				(RZNode databaseKeyFor: 'aaa') -> #primary.
				(RZNode databaseKeyFor: 'ccc') -> #secondary } asDictionary
		seenAt: nil.
	self
		assert: (discovery openDatabasesOf: other)
		equals: (Dictionary newFrom: {
					 ('aaa' -> #primary).
					 ('bbb' -> #primary).
					 ('ccc' -> #secondary) }).
	self assert: (discovery roleOf: 'aaa' on: other) equals: #primary.
	self assert: (discovery roleOf: 'bbb' on: other) equals: #primary.
	self assert: (discovery holdsDatabase: 'ccc' on: other)
]

{ #category : 'tests' }
RZDiscoveryTest >> testAMemberIsUnderstoodInEachOfTheThreeForms [
	"The list, the map and the keys: three members, and the reader asks the same
	four questions of each."

	| old map keys |
	old := self member: (self otherOn: 9002) publishedTheOldList: #( 'aaa' ).
	map := self
		       member: (self otherOn: 9003)
		       hasOpen: (Dictionary newFrom: { 'aaa' -> #primary }).
	keys := self
		        member: (self otherOn: 9004)
		        hasKeys: (Dictionary newFrom: { 'aaa' -> #primary }).
	{ old. map. keys } do: [ :each |
		self assert: (discovery openDatabasesOf: each) keys asArray equals: #( 'aaa' ).
		self assert: (discovery holdsDatabase: 'aaa' on: each).
		self deny: (discovery holdsDatabase: 'zzz' on: each).
		self assert: (discovery roleOf: 'zzz' on: each) isNil ].
	self assert: (discovery roleOf: 'aaa' on: old) isNil.
	self assert: (discovery roleOf: 'aaa' on: map) equals: #primary.
	self assert: (discovery roleOf: 'aaa' on: keys) equals: #primary.
	self assert: (discovery membersWithDatabaseOpen: 'aaa') size equals: 3
]

{ #category : 'tests' }
RZDiscoveryTest >> testAKeyWithoutARoleIsStillOpen [
	"nil is a value like any other: the database is held, in no role that was said."

	| other |
	other := self
		         member: (self otherOn: 9002)
		         hasKeys: (Dictionary newFrom: { 'aaa' -> nil }).
	self assert: (discovery holdsDatabase: 'aaa' on: other).
	self assert: (discovery roleOf: 'aaa' on: other) isNil.
	self assert: (discovery openDatabasesOf: other) keys asArray equals: #( 'aaa' )
]

{ #category : 'tests' }
RZDiscoveryTest >> testTheQuestionsPerCallAskForTheOneKeyAndDoNotScan [
	"roleOf:on: and holdsDatabase:on: run between the services on every call; a
	scan of every key of every member would be the price of the prefix. Only
	#openDatabasesOf: reads by prefix."

	| other |
	gossiper := RZPrefixScanCountingGossiper new
		            address: #[ 127 0 0 1 ];
		            port: 9001;
		            yourself.
	gossiper
		recordMember: gossiper localEndpoint
		values: Dictionary new
		seenAt: nil.
	discovery := RZDiscovery on: gossiper.
	other := self
		         member: (self otherOn: 9002)
		         hasKeys: (Dictionary newFrom: { 'aaa' -> #primary }).
	discovery roleOf: 'aaa' on: other.
	discovery roleOf: 'zzz' on: other.
	discovery holdsDatabase: 'aaa' on: other.
	discovery holdsDatabase: 'zzz' on: other.
	discovery membersWithDatabaseOpen: 'aaa'.
	self assert: gossiper scans equals: 0.
	discovery openDatabasesOf: other.
	self assert: gossiper scans equals: 1
]

{ #category : 'tests' }
RZDiscoveryTest >> testAMemberThatSaidNothingHasNothingOpen [
	"Heard from, and silent about databases. Empty, not nil - a member that holds
	none says exactly the same thing, and neither is an error."

	| other |
	other := self otherOn: 9002.
	gossiper recordMember: other values: Dictionary new seenAt: nil.
	self assertEmpty: (discovery openDatabasesOf: other)
]

{ #category : 'tests' }
RZDiscoveryTest >> testAnImageFromBeforeTheRoleIsStillRead [
	"During a rollout both forms are on the air. The older one is read as ids
	without a role rather than refused, because a reader that breaks on it breaks on
	exactly the members that have not been restarted yet."

	| other |
	other := self member: (self otherOn: 9002) publishedTheOldList: #( 'aaa' ).
	self assert: (discovery openDatabasesOf: other) keys asArray equals: #( 'aaa' ).
	self assert: (discovery membersWithDatabaseOpen: 'aaa') size equals: 1.
	self assert: (discovery roleOf: 'aaa' on: other) isNil
]

{ #category : 'tests' }
RZDiscoveryTest >> testAnUnknownMemberHasNothingOpen [

	self assertEmpty: (discovery openDatabasesOf: (self otherOn: 9009))
]

{ #category : 'tests' }
RZDiscoveryTest >> testNobodyHoldsADatabaseThatIsNotOpenAnywhere [

	self
		member: (self otherOn: 9002)
		hasOpen: (Dictionary newFrom: { 'aaa' -> #primary }).
	self assertEmpty: (discovery membersWithDatabaseOpen: 'zzz').
	self assert: (discovery roleOf: 'zzz' on: (self otherOn: 9002)) isNil
]

{ #category : 'tests' }
RZDiscoveryTest >> testSeveralMembersCanHoldOneDatabaseOpen [
	"In replication mode this is the ordinary case (Norbert, 2026-09-25): a database
	is open on several images, and full - that is, as primary - on exactly one. The
	others hold a replica.

	So several answers are not by themselves a finding. Two of them calling
	themselves primary would be, and that is what the role is for - the count of
	members does not say it, #roleOf:on: does."

	self
		member: (self otherOn: 9002)
		hasOpen: (Dictionary newFrom: { 'bbb' -> #primary }).
	self
		member: (self otherOn: 9003)
		hasOpen: (Dictionary newFrom: { 'bbb' -> #secondary }).
	self assert: (discovery membersWithDatabaseOpen: 'bbb') size equals: 2.
	self
		assert: (discovery roleOf: 'bbb' on: (self otherOn: 9002))
		equals: #primary.
	self
		assert: (discovery roleOf: 'bbb' on: (self otherOn: 9003))
		equals: #secondary
]

{ #category : 'tests' }
RZDiscoveryTest >> testTheDatabasesOfAMemberAreWhatItSaid [

	| other |
	other := self
		         member: (self otherOn: 9002)
		         hasOpen: (Dictionary newFrom: {
					         ('aaa' -> #primary).
					         ('bbb' -> #secondary) }).
	self
		assert: (discovery openDatabasesOf: other)
		equals: (Dictionary newFrom: {
					 ('aaa' -> #primary).
					 ('bbb' -> #secondary) })
]
