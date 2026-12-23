Extension { #name : 'RZCluster' }

{ #category : '*Rhizome-Soil' }
RZCluster >> replicaSetForKey: aString [ 
	| replicaSet |
	replicaSet := RZReplicaSet new key: aString; cluster: self.
	(self placementStrategy hostNamesForKey: aString) do: [ :name | | replica |
		replica := (name = self localHost name)
			ifTrue: [ RZLocalReplica new ]
			ifFalse: [ RZRemoteReplica new ].
		replicaSet addReplica: (replica
			replicaSet: replicaSet;
			node: ((self hostWithName: name) resolveNodeForKey: aString) ) ].
	^ replicaSet 
]
