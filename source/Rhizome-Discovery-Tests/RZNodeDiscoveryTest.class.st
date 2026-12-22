"
The first stage of discovery seen from the node: it holds a gossiper, publishes the address it is reachable under rather than the one the machine calls itself, and says what kind of node it is - nothing else.

No sockets here. The gossiper is configured but never started; what is checked is what lands in the gossip state, not that it travels. That it travels is the simulator's job, one stage further on.
"
Class {
	#name : 'RZNodeDiscoveryTest',
	#superclass : 'TestCase',
	#instVars : [
		'host',
		'node',
		'gossiper'
	],
	#category : 'Rhizome-Discovery-Tests',
	#package : 'Rhizome-Discovery-Tests'
}

{ #category : 'running' }
RZNodeDiscoveryTest >> setUp [
	super setUp.
	host := RZLocalHost name: #node1 address: '127.0.0.1'.
	node := RZLocalNode port: 4850.
	host addNode: node.
	node offers: 'apptive-base' at: '10.10.0.6:3601'.
	gossiper := Gossiper new
		            port: 9001;
		            yourself.
	node gossiper: gossiper.
	"A gossiper knows nobody, not even itself, until it first touches its own state."
	gossiper
		recordMember: gossiper localEndpoint
		values: Dictionary new
		seenAt: nil
]

{ #category : 'tests' }
RZNodeDiscoveryTest >> testAPromotionIsOneChange [
	"One key per database, so the entry changes its role in a single value with a
	single version."

	| version |
	node hasOpenDatabases: (Dictionary newFrom: { 'aaa' -> #secondary }).
	version := self versionOfDatabase: 'aaa'.
	node hasOpenDatabases: (Dictionary newFrom: { 'aaa' -> #primary }).
	self assert: (self versionOfDatabase: 'aaa') equals: version + 1.
	self
		assert: (node discovery roleOf: 'aaa' on: node gossipEndpoint)
		equals: #primary
]

{ #category : 'tests' }
RZNodeDiscoveryTest >> testASeedListMayContainTheNodeItself [
	"Gossip leaves itself out when it picks whom to talk to, so a deployment can
	hand every node the same list."
	node seedsFromConfiguration: '127.0.0.1:9001, 10.10.1.3'.
	self assert: (node seeds includes: node gossipEndpoint).
	self deny: (node gossiper randomNodes includes: node gossipEndpoint)
]

{ #category : 'tests' }
RZNodeDiscoveryTest >> testAWithdrawnServiceIsGone [
	"With this protocol it can: the service leaves #services and its key is
	deleted, so that a reader finds it absent; announcing again does not bring it
	back."

	node offers: 'apptive-account' at: '10.10.0.6:3602'.
	node announceServices.
	node withdraws: 'apptive-base'.
	self deny: (node services includesKey: 'apptive-base').
	self
		assert: (node servicesOfMember: node gossipEndpoint) keys asArray
		equals: #( 'apptive-account' ).
	self assertEmpty: (node discovery membersOffering: 'apptive-base').
	node announceServices.
	self assertEmpty: (node discovery membersOffering: 'apptive-base').
	node withdraws: 'apptive-base'.
	node withdraws: 'never-offered'.
	self assert: (node discovery membersOffering: 'apptive-account') size equals: 1
]

{ #category : 'tests' }
RZNodeDiscoveryTest >> testAnnouncesNothingBesidesItsServices [
	"One key per service and nothing else - no stage, no version, no capability."

	node announceServices.
	self
		assert: (gossiper valuesWithKeyPrefix: '' atMember: gossiper localEndpoint) keys asArray
		equals: (Array with: (RZNode serviceKeyFor: 'apptive-base'))
]

{ #category : 'tests' }
RZNodeDiscoveryTest >> testAnnouncesWhereItsServiceIs [
	"The value is the endpoint the service answers at, not the gossip endpoint. The
	two coincide only where a deployment makes them."

	node announceServices.
	self
		assert: (gossiper stateAt: (RZNode serviceKeyFor: 'apptive-base'))
		equals: '10.10.0.6:3601'
]

{ #category : 'tests' }
RZNodeDiscoveryTest >> testBusyIsPublishedUnderAKeyOfItsOwn [
	"Its own key, so that a partial delta carries the load and not the databases."

	| openVersion |
	node hasOpenDatabases: (Dictionary newFrom: { 'aaa' -> #primary }).
	openVersion := self versionOfDatabase: 'aaa'.
	node busy: 7.
	self assert: (gossiper stateAt: RZNode busyKey) equals: 7.
	self assert: (self versionOfDatabase: 'aaa') equals: openVersion.
	self
		assert: (gossiper versionOfKey: RZNode busyKey atMember: gossiper localEndpoint)
		equals: openVersion + 1
]

{ #category : 'tests' }
RZNodeDiscoveryTest >> testBusyMustBeAWholeNumberFromZeroToTen [
	self should: [ node busy: 11 ] raise: Error.
	self should: [ node busy: -1 ] raise: Error.
	self should: [ node busy: 3.5 ] raise: Error.
	self should: [ node busy: nil ] raise: Error.
	node busy: 0.
	node busy: 10.
	self assert: (node discovery busyOf: node gossipEndpoint) equals: 10
]

{ #category : 'tests' }
RZNodeDiscoveryTest >> testBusyOfAMemberThatSaidNothingIsInTheMiddle [
	"Neither preferred nor avoided. Whoever has to tell it from a value asks with
	#busyOf:ifAbsent:."

	self assert: (node discovery busyOf: node gossipEndpoint) equals: 5.
	self
		assert: (node discovery busyOf: node gossipEndpoint ifAbsent: [ nil ])
		equals: nil.
	self
		assert: (node discovery busyOf: (GossipEndpoint address: #[ 10 9 9 9 ] port: 1))
		equals: 5.
	self
		assert: (node discovery
				 busyOf: (GossipEndpoint address: #[ 10 9 9 9 ] port: 1)
				 ifAbsent: [ 7 ])
		equals: 7
]

{ #category : 'tests' }
RZNodeDiscoveryTest >> testBusyReadsBackWhatTheNodePublished [
	node busy: 3.
	self assert: (node discovery busyOf: node gossipEndpoint) equals: 3.
	node busy: 8.
	self assert: (node discovery busyOf: node gossipEndpoint) equals: 8
]

{ #category : 'tests' }
RZNodeDiscoveryTest >> testDiscoverySeesTheSameMembers [
	self assert: (node discovery includesMember: node gossipEndpoint)
]

{ #category : 'tests' }
RZNodeDiscoveryTest >> testGossipEndpointIsAddressAndGossipPort [
	self assert: node gossipEndpoint address equals: node publishedAddress.
	self assert: node gossipEndpoint port equals: 9001.
	self deny: node gossipEndpoint port equals: node port
]

{ #category : 'tests' }
RZNodeDiscoveryTest >> testOneSeedWithoutAPortTakesTheGossipDefault [

	self
		assert: (RZDiscovery seedFrom: ' 10.10.1.2 ') port
		equals: GossipServer new defaultPort
]

{ #category : 'tests' }
RZNodeDiscoveryTest >> testPublishesTheAddressOfItsHostAndNotTheMachineName [
	"GossipServer would otherwise answer NetNameResolver localHostName, which is
	whatever this machine calls itself - see the comment on RZNode>>gossiper:."
	self assert: node publishedAddress equals: (NetNameResolver addressForName: '127.0.0.1').
	self assert: gossiper address equals: node publishedAddress
]

{ #category : 'tests' }
RZNodeDiscoveryTest >> testReadsASeedListFromConfiguration [
	| seeds |
	seeds := RZDiscovery seedsFrom: '10.10.1.2, 10.10.1.3:1998'.
	self assert: seeds size equals: 2.
	self assert: seeds first address equals: (NetNameResolver addressForName: '10.10.1.2').
	self assert: seeds first port equals: GossipServer new defaultPort.
	self assert: seeds second port equals: 1998
]

{ #category : 'tests' }
RZNodeDiscoveryTest >> testReadsOneSeedFromConfiguration [
	"What a deployment that can hand over a list uses, one entry at a time."

	| seed |
	seed := RZDiscovery seedFrom: '10.10.1.2:1998'.
	self
		assert: seed address
		equals: (NetNameResolver addressForName: '10.10.1.2').
	self assert: seed port equals: 1998
]

{ #category : 'tests' }
RZNodeDiscoveryTest >> testReadsTheServicesAnotherNodeAnnounced [
	"Never heard of, heard of but silent, and heard of with a service - three
	answers, and the first two are the same empty one."

	| other |
	other := GossipEndpoint address: (NetNameResolver addressForName: '127.0.0.2') port: 9001.
	self assertEmpty: (node servicesOfMember: other).
	gossiper recordMember: other values: Dictionary new seenAt: nil.
	self assertEmpty: (node servicesOfMember: other).
	gossiper
		recordMember: other
		values: { (RZNode serviceKeyFor: 'apptive-metabase') -> '10.10.0.7:3800' } asDictionary
		seenAt: nil.
	self
		assert: ((node servicesOfMember: other) at: 'apptive-metabase')
		equals: '10.10.0.7:3800'
]

{ #category : 'tests' }
RZNodeDiscoveryTest >> testSayingTheSameBusyTwiceMovesNothing [
	| version |
	node busy: 4.
	version := (gossiper versionOfKey: RZNode busyKey atMember: gossiper localEndpoint).
	node busy: 4.
	self
		assert: (gossiper versionOfKey: RZNode busyKey atMember: gossiper localEndpoint)
		equals: version.
	node busy: 5.
	self
		assert: (gossiper versionOfKey: RZNode busyKey atMember: gossiper localEndpoint)
		equals: version + 1
]

{ #category : 'tests' }
RZNodeDiscoveryTest >> testSayingTheSameThingTwiceMovesNothing [

	| version |
	node hasOpenDatabases: (Dictionary newFrom: { 'aaa' -> #primary }).
	version := self versionOfDatabase: 'aaa'.
	node hasOpenDatabases: (Dictionary newFrom: { 'aaa' -> #primary }).
	self assert: (self versionOfDatabase: 'aaa') equals: version.
	self
		assert: (gossiper table ownState maxVersion)
		equals: version
]

{ #category : 'tests' }
RZNodeDiscoveryTest >> testSayingWhatIsOpenReplacesWhatWasSaidBefore [
	"State and not events: every call says the whole answer, so a database that
	closed is gone from it; the node deletes the key for it."

	node hasOpenDatabases: (Dictionary newFrom: {
			 ('aaa' -> #primary).
			 ('bbb' -> #primary) }).
	node hasOpenDatabases: (Dictionary newFrom: { 'bbb' -> #primary }).
	self
		assert: (node discovery openDatabasesOf: node gossipEndpoint) keys asArray
		equals: #( 'bbb' )
]

{ #category : 'tests' }
RZNodeDiscoveryTest >> testSaysWhichDatabasesItHasOpenAndAsWhat [

	node hasOpenDatabases: (Dictionary newFrom: {
			 ('aaa' -> #primary).
			 ('bbb' -> #secondary) }).
	self
		assert: (gossiper stateAt: (RZNode databaseKeyFor: 'aaa'))
		equals: #primary.
	self
		assert: (gossiper stateAt: (RZNode databaseKeyFor: 'bbb'))
		equals: #secondary
]

{ #category : 'tests' }
RZNodeDiscoveryTest >> testSeedListToleratesSpacingAndTrailingSeparators [
	self assert: (RZDiscovery seedsFrom: '  10.10.1.2 ,, 10.10.1.3 , ') size equals: 2.
	self assert: (RZDiscovery seedsFrom: '') isEmpty
]

{ #category : 'tests' }
RZNodeDiscoveryTest >> testTakesItsSeedsFromConfiguration [
	node seedsFromConfiguration: '10.10.1.2, 10.10.1.3:1998'.
	self assert: node seeds size equals: 2.
	self assert: node gossiper seedNodes equals: node seeds
]

{ #category : 'tests' }
RZNodeDiscoveryTest >> testTheDiscoveryReadsItBack [
	"The two halves meet: what the node published is what the discovery answers for
	this member."

	node announceServices.
	node hasOpenDatabases: (Dictionary newFrom: { 'aaa' -> #primary }).
	self
		assert: (node discovery openDatabasesOf: node gossipEndpoint)
		equals: (Dictionary newFrom: { 'aaa' -> #primary }).
	self
		assert: (node discovery membersWithDatabaseOpen: 'aaa') asArray
		equals: (Array with: node gossipEndpoint)
]

{ #category : 'tests' }
RZNodeDiscoveryTest >> testWithNothingOpenItSaysSo [
	"An empty answer is an answer: an image that closed its last database must not
	keep looking as it did before, so the last key is deleted and not left."

	node hasOpenDatabases: (Dictionary newFrom: { 'aaa' -> #primary }).
	node hasOpenDatabases: Dictionary new.
	self assertEmpty: (node discovery openDatabasesOf: node gossipEndpoint).
	self deny: (node discovery holdsDatabase: 'aaa' on: node gossipEndpoint)
]

{ #category : 'accessing' }
RZNodeDiscoveryTest >> versionOfDatabase: anId [
	"The version of the key an open database is said under."

	^ gossiper
		  versionOfKey: (RZNode databaseKeyFor: anId)
		  atMember: gossiper localEndpoint
]
