"
What RZDiscovery reads of the older forms of the open databases of a member: the map under one key, id -> role, and the plain list of ids from before the role. Both are what a gossiper that speaks the legacy protocol, and so cannot delete a key, puts on the air, and the tests of this class name that protocol. Read with the key form, which is what RZDiscoveryTest does under scuttlebutt, they are united.

No sockets: endpoints are put into the gossiper by hand, exactly as an arriving delta would leave them.
"
Class {
	#name : 'RZDiscoveryLegacyMapTest',
	#superclass : 'TestCase',
	#instVars : [
		'gossiper',
		'discovery'
	],
	#category : 'Rhizome-Discovery-Tests',
	#package : 'Rhizome-Discovery-Tests'
}

{ #category : 'running' }
RZDiscoveryLegacyMapTest >> member: anEndpoint hasKeys: aDictionaryOfIdsAndRoles [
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
RZDiscoveryLegacyMapTest >> member: anEndpoint hasOpen: aDictionaryOfIdsAndRoles [

	gossiper
		recordMember: anEndpoint
		values: { RZNode openDatabasesKey -> aDictionaryOfIdsAndRoles } asDictionary
		seenAt: nil.
	^ anEndpoint
]

{ #category : 'running' }
RZDiscoveryLegacyMapTest >> member: anEndpoint publishedTheOldList: aCollectionOfIds [
	"What an image from before the role puts on the air: a plain list."

	gossiper
		recordMember: anEndpoint
		values: { RZNode openDatabasesKey -> aCollectionOfIds asArray } asDictionary
		seenAt: nil.
	^ anEndpoint
]

{ #category : 'running' }
RZDiscoveryLegacyMapTest >> otherOn: aPort [
	^ GossipEndpoint address: #[ 127 0 0 1 ] port: aPort
]

{ #category : 'running' }
RZDiscoveryLegacyMapTest >> setUp [
	super setUp.
	gossiper := Gossiper new
		address: #[127 0 0 1];
		port: 9001;
		seedNodes: { GossipEndpoint address: #[127 0 0 1] port: 9002 };
		protocolName: #legacy;
		yourself.
	gossiper
		recordMember: gossiper localEndpoint
		values: Dictionary new
		seenAt: nil.
	discovery := RZDiscovery on: gossiper
]

{ #category : 'tests' }
RZDiscoveryLegacyMapTest >> testAKeyAndTheMapOfOneMemberAreUnited [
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
RZDiscoveryLegacyMapTest >> testAMemberIsUnderstoodInEachOfTheThreeForms [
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
RZDiscoveryLegacyMapTest >> testAnImageFromBeforeTheRoleIsStillRead [
	"During a rollout both forms are on the air. The older one is read as ids
	without a role rather than refused, because a reader that breaks on it breaks on
	exactly the members that have not been restarted yet."

	| other |
	other := self member: (self otherOn: 9002) publishedTheOldList: #( 'aaa' ).
	self assert: (discovery openDatabasesOf: other) keys asArray equals: #( 'aaa' ).
	self assert: (discovery membersWithDatabaseOpen: 'aaa') size equals: 1.
	self assert: (discovery roleOf: 'aaa' on: other) isNil
]
