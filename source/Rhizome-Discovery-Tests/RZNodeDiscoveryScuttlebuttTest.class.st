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

{ #category : 'tests' }
RZNodeDiscoveryScuttlebuttTest >> testAPromotionIsOneChange [
	"One key per database, so the entry changes its role in a single value with a
	single version; the map of the legacy protocol does the same in one value."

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
RZNodeDiscoveryScuttlebuttTest >> testBusyIsPublishedUnderAKeyOfItsOwn [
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
RZNodeDiscoveryScuttlebuttTest >> testSayingTheSameThingTwiceMovesNothing [

	| version |
	node hasOpenDatabases: (Dictionary newFrom: { 'aaa' -> #primary }).
	version := self versionOfDatabase: 'aaa'.
	node hasOpenDatabases: (Dictionary newFrom: { 'aaa' -> #primary }).
	self assert: (self versionOfDatabase: 'aaa') equals: version.
	self
		assert: (gossiper protocol table ownState maxVersion)
		equals: version
]

{ #category : 'tests' }
RZNodeDiscoveryScuttlebuttTest >> testSayingWhatIsOpenReplacesWhatWasSaidBefore [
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
RZNodeDiscoveryScuttlebuttTest >> testSaysWhichDatabasesItHasOpenAndAsWhat [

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
RZNodeDiscoveryScuttlebuttTest >> testWithNothingOpenItSaysSo [
	"An empty answer is an answer: an image that closed its last database must not
	keep looking as it did before, so the last key is deleted and not left."

	node hasOpenDatabases: (Dictionary newFrom: { 'aaa' -> #primary }).
	node hasOpenDatabases: Dictionary new.
	self assertEmpty: (node discovery openDatabasesOf: node gossipEndpoint).
	self deny: (node discovery holdsDatabase: 'aaa' on: node gossipEndpoint)
]

{ #category : 'tests' }
RZNodeDiscoveryScuttlebuttTest >> testWithdrawingAServiceDependsOnTheProtocol [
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

{ #category : 'accessing' }
RZNodeDiscoveryScuttlebuttTest >> versionOfDatabase: anId [
	"The version of the key an open database is said under."

	^ gossiper
		  versionOfKey: (RZNode databaseKeyFor: anId)
		  atMember: gossiper localEndpoint
]
