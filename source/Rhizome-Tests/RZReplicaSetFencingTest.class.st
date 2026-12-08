Class {
	#name : 'RZReplicaSetFencingTest',
	#superclass : 'TestCase',
	#instVars : [
		'cluster',
		'replicaSet',
		'localReplica',
		'remoteReplica'
	],
	#category : 'Rhizome-Tests',
	#package : 'Rhizome-Tests'
}

{ #category : 'running' }
RZReplicaSetFencingTest >> keyRankedFirstOn: aHostName [
	"A key that placement puts first on the named host - rank, not the key, is what
	decides who counts as primary, so the test picks its key by rank."

	^ ((1 to: 200) collect: [ :i | 'db-', i printString ])
		detect: [ :each | (cluster placementStrategy hostNameForKey: each) = aHostName ]
]

{ #category : 'running' }
RZReplicaSetFencingTest >> setUp [
	super setUp.
	cluster := RZCluster new.
	cluster localAddress: '127.0.0.1'.
	cluster buildHostsFromList: { #hostA -> '127.0.0.1'. #hostB -> '10.0.0.2' }
]

{ #category : 'running' }
RZReplicaSetFencingTest >> setUpReplicaSetForKey: aString [
	| localImage remoteImage |
	localImage := RZLocalNode port: 9001.
	cluster localHost addNode: localImage.
	remoteImage := RZRemoteNode port: 9002.
	(cluster hostWithName: #hostB) addNode: remoteImage.
	replicaSet := RZReplicaSet new key: aString; cluster: cluster; yourself.
	localReplica := RZLocalReplica new replicaSet: replicaSet; node: localImage; yourself.
	remoteReplica := RZRemoteReplica new replicaSet: replicaSet; node: remoteImage; yourself.
	replicaSet addReplica: localReplica.
	replicaSet addReplica: remoteReplica
]

{ #category : 'tests' }
RZReplicaSetFencingTest >> testNotRankedFirstMarksLocalReplicaStale [
	self setUpReplicaSetForKey: (self keyRankedFirstOn: #hostB).
	self deny: localReplica isStale.
	replicaSet handleRemoteAheadOf: remoteReplica status: nil.
	self assert: localReplica isStale
]

{ #category : 'tests' }
RZReplicaSetFencingTest >> testRankedFirstRefusesToGuess [
	self setUpReplicaSetForKey: (self keyRankedFirstOn: #hostA).
	self should: [ replicaSet handleRemoteAheadOf: remoteReplica status: nil ] raise: Error.
	self deny: localReplica isStale
]
