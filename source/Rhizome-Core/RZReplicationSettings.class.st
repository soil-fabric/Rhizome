"
What is settled about one key and travels with its data: the #pool it belongs to, the #targetPool while it is being moved to another, its #replicationFactor and #quality, and a #version that counts every change, so that of two copies the higher one is the newer.

The settings live in a small STON file, #fileName, in the directory the application names for the key. They are read without opening what else lies there (#in:), and a directory without the file answers the defaults: no pool, which is the pool of the machines that name none, three copies, written asynchronously, version 0. So nothing needs a file until it differs from the default.

#writeIn: counts the version up and replaces the file in one step: it writes a file beside it and renames that over the old one, so a reader sees the old settings or the new ones and never half of either. Only the image that holds the key writes, so the file has one writer.

The file is a plain map and names no class. What it holds beyond the keys known here is kept in #properties and written back, so an image that does not know a newer key does not lose it.
"
Class {
	#name : 'RZReplicationSettings',
	#superclass : 'Object',
	#instVars : [
		'pool',
		'targetPool',
		'replicationFactor',
		'quality',
		'version',
		'properties'
	],
	#category : 'Rhizome-Core',
	#package : 'Rhizome-Core'
}

{ #category : 'defaults' }
RZReplicationSettings class >> defaultQuality [
	^ 'asynchronous'
]

{ #category : 'defaults' }
RZReplicationSettings class >> defaultReplicationFactor [
	^ 3
]

{ #category : 'accessing' }
RZReplicationSettings class >> fileName [
	^ 'replication-settings.ston'
]

{ #category : 'instance creation' }
RZReplicationSettings class >> from: aDictionary [
	"The settings a file holds. Anything but a map is refused: settings that cannot
	be read must not turn into the defaults, which would put the key in another pool."

	aDictionary isDictionary ifFalse: [
		^ self error: 'replication settings are not a map' ].
	^ self new
		  setProperties: aDictionary;
		  yourself
]

{ #category : 'instance creation' }
RZReplicationSettings class >> in: aDirectory [
	"The settings of the key whose data lies in that directory, the defaults where
	it holds no file. The file is opened and not asked for first: one trip to the
	file system instead of two, and no moment between the two in which it changes."

	| file |
	file := aDirectory asFileReference / self fileName.
	^ self from: ([ file readStreamDo: [ :stream | STON fromStream: stream ] ]
			   on: FileDoesNotExistException
			   do: [ ^ self new ])
]

{ #category : 'converting' }
RZReplicationSettings >> asDictionary [
	"What the file holds: the known keys first and in a fixed order, a pool only
	where there is one, then what was read and not understood."

	| dictionary |
	dictionary := OrderedDictionary new.
	pool ifNotNil: [ dictionary at: 'pool' put: pool ].
	targetPool ifNotNil: [ dictionary at: 'targetPool' put: targetPool ].
	dictionary
		at: 'replicationFactor' put: replicationFactor;
		at: 'quality' put: quality;
		at: 'version' put: version.
	properties keysAndValuesDo: [ :key :value |
		dictionary at: key put: value ].
	^ dictionary
]

{ #category : 'initialization' }
RZReplicationSettings >> initialize [
	super initialize.
	replicationFactor := self class defaultReplicationFactor.
	quality := self class defaultQuality.
	version := 0.
	properties := OrderedDictionary new
]

{ #category : 'accessing' }
RZReplicationSettings >> pool [
	"The pool the key belongs to, or nil for the pool of the machines that name none."

	^ pool
]

{ #category : 'accessing' }
RZReplicationSettings >> pool: aPoolName [
	pool := self poolNameFrom: aPoolName
]

{ #category : 'private' }
RZReplicationSettings >> poolNameFrom: anObject [
	"a pool as it is kept: trimmed, and nil where nothing is left"

	| name |
	anObject ifNil: [ ^ nil ].
	name := anObject asString trimBoth.
	^ name ifEmpty: [ nil ]
]

{ #category : 'printing' }
RZReplicationSettings >> printOn: aStream [
	super printOn: aStream.
	aStream << '(' << (pool ifNil: [ 'no pool' ]) << ', version '.
	version printOn: aStream.
	aStream << ')'
]

{ #category : 'accessing' }
RZReplicationSettings >> properties [
	"What the file held beyond the keys known here."

	^ properties
]

{ #category : 'accessing' }
RZReplicationSettings >> quality [
	^ quality
]

{ #category : 'accessing' }
RZReplicationSettings >> quality: aString [
	quality := aString
]

{ #category : 'accessing' }
RZReplicationSettings >> replicationFactor [
	^ replicationFactor
]

{ #category : 'accessing' }
RZReplicationSettings >> replicationFactor: anInteger [
	replicationFactor := anInteger
]

{ #category : 'private' }
RZReplicationSettings >> setProperties: aDictionary [
	| rest |
	rest := OrderedDictionary new.
	aDictionary keysAndValuesDo: [ :key :value |
		rest at: key asString put: value ].
	pool := self poolNameFrom: (rest removeKey: 'pool' ifAbsent: [ nil ]).
	targetPool := self poolNameFrom:
		              (rest removeKey: 'targetPool' ifAbsent: [ nil ]).
	replicationFactor := rest
		                     removeKey: 'replicationFactor'
		                     ifAbsent: [ self class defaultReplicationFactor ].
	quality := rest
		           removeKey: 'quality'
		           ifAbsent: [ self class defaultQuality ].
	version := rest removeKey: 'version' ifAbsent: [ 0 ].
	properties := rest
]

{ #category : 'accessing' }
RZReplicationSettings >> targetPool [
	"The pool the key is being moved to, or nil while it is not being moved."

	^ targetPool
]

{ #category : 'accessing' }
RZReplicationSettings >> targetPool: aPoolName [
	targetPool := self poolNameFrom: aPoolName
]

{ #category : 'accessing' }
RZReplicationSettings >> version [
	"How often these settings were written: 0 for those no file holds."

	^ version
]

{ #category : 'writing' }
RZReplicationSettings >> writeIn: aDirectory [
	"Make these the settings of the key whose data lies in that directory, as the
	next version. Written beside the file and renamed over it: the rename of the
	disk replaces the old file in one step, where the file system's own would
	refuse because it is there. Written the JSON way, which STON reads: a map in
	a fixed order that names no class."

	| directory temporary |
	directory := aDirectory asFileReference.
	temporary := directory / (self class fileName , '.tmp').
	temporary ensureDelete.
	version := version + 1.
	temporary writeStreamDo: [ :stream |
		STON put: self asDictionary asJsonOnStreamPretty: stream ].
	directory fileSystem store
		rename: temporary resolve path
		to: (directory / self class fileName) resolve path
]
