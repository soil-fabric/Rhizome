"
The settings of a key, read from and written to a directory on the disk: the memory file system refuses the rename over a file that is there, and that rename is what is tested.
"
Class {
	#name : 'RZReplicationSettingsTest',
	#superclass : 'TestCase',
	#instVars : [
		'directory'
	],
	#category : 'Rhizome-Discovery-Tests',
	#package : 'Rhizome-Discovery-Tests'
}

{ #category : 'running' }
RZReplicationSettingsTest >> setUp [
	super setUp.
	directory := FileLocator temp / ('rz-settings-' , UUID new asString).
	directory ensureCreateDirectory
]

{ #category : 'running' }
RZReplicationSettingsTest >> tearDown [
	directory ensureDeleteAll.
	super tearDown
]

{ #category : 'tests' }
RZReplicationSettingsTest >> testADirectoryWithoutAFileAnswersTheDefaults [
	| settings |
	settings := RZReplicationSettings in: directory.
	self assert: settings pool isNil.
	self assert: settings targetPool isNil.
	self assert: settings replicationFactor equals: 3.
	self assert: settings quality equals: 'asynchronous'.
	self assert: settings version equals: 0
]

{ #category : 'tests' }
RZReplicationSettingsTest >> testAFileThatIsNoMapIsRefused [
	"and does not read as the defaults"

	directory / RZReplicationSettings fileName writeStreamDo: [ :stream |
		stream << '''paid''' ].
	self should: [ RZReplicationSettings in: directory ] raise: Error
]

{ #category : 'tests' }
RZReplicationSettingsTest >> testAKeyNotKnownHereIsWrittenBack [
	| settings |
	directory / RZReplicationSettings fileName writeStreamDo: [ :stream |
		stream << '{ "pool" : "paid", "version" : 4, "location" : "fra" }' ].
	settings := RZReplicationSettings in: directory.
	self assert: (settings properties at: 'location') equals: 'fra'.
	settings writeIn: directory.
	self
		assert: ((RZReplicationSettings in: directory) properties at: 'location')
		equals: 'fra'
]

{ #category : 'tests' }
RZReplicationSettingsTest >> testAnEmptyPoolIsNoPool [
	self assert: (RZReplicationSettings new pool: '  ') pool isNil.
	self assert: (RZReplicationSettings new pool: ' paid ') pool equals: 'paid'
]

{ #category : 'tests' }
RZReplicationSettingsTest >> testEveryWriteCountsTheVersionUp [
	| settings |
	settings := RZReplicationSettings new.
	settings writeIn: directory.
	self assert: (RZReplicationSettings in: directory) version equals: 1.
	settings
		pool: 'paid';
		writeIn: directory.
	self assert: (RZReplicationSettings in: directory) version equals: 2.
	self assert: (RZReplicationSettings in: directory) pool equals: 'paid'
]

{ #category : 'tests' }
RZReplicationSettingsTest >> testNothingIsLeftBesideTheFile [
	RZReplicationSettings new
		writeIn: directory;
		writeIn: directory.
	self
		assert: (directory children collect: [ :each | each basename ])
		equals: { RZReplicationSettings fileName }
]

{ #category : 'tests' }
RZReplicationSettingsTest >> testTheFileNamesNoClass [
	"a plain map, so that renaming a class leaves every file readable"

	RZReplicationSettings new
		pool: 'paid';
		writeIn: directory.
	self assert:
		((directory / RZReplicationSettings fileName) contents trimBoth
			 beginsWith: '{')
]

{ #category : 'tests' }
RZReplicationSettingsTest >> testWhatIsWrittenIsReadAgain [
	| settings |
	RZReplicationSettings new
		pool: 'paid';
		targetPool: 'free';
		replicationFactor: 2;
		quality: 'synchronous';
		writeIn: directory.
	settings := RZReplicationSettings in: directory.
	self assert: settings pool equals: 'paid'.
	self assert: settings targetPool equals: 'free'.
	self assert: settings replicationFactor equals: 2.
	self assert: settings quality equals: 'synchronous'.
	self assert: settings version equals: 1
]
