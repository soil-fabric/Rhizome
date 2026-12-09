Extension { #name : 'RZNode' }

{ #category : '*Rhizome-Placement' }
RZNode >> defaultRanking [
	"Rendezvous hashing, which needs no cluster to rank host names. Beside
	RZCluster>>defaultPlacementStrategy: the model asks, the placement package
	answers, and Rhizome-Core stays free of the hash."

	^ RZRendezvousHashingStrategy new
]
