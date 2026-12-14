"
A gossiper that counts how often it is asked for the keys of a member by prefix, which is what a reader that goes through every key of every member does.
"
Class {
	#name : 'RZPrefixScanCountingGossiper',
	#superclass : 'Gossiper',
	#instVars : [
		'scans'
	],
	#category : 'Rhizome-Discovery-Tests',
	#package : 'Rhizome-Discovery-Tests'
}

{ #category : 'accessing' }
RZPrefixScanCountingGossiper >> scans [

	^ scans ifNil: [ 0 ]
]

{ #category : 'accessing' }
RZPrefixScanCountingGossiper >> valuesWithKeyPrefix: aString atMember: anEndpoint [

	scans := self scans + 1.
	^ super valuesWithKeyPrefix: aString atMember: anEndpoint
]
