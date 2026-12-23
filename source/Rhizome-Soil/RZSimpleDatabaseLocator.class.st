Class {
	#name : 'RZSimpleDatabaseLocator',
	#superclass : 'Object',
	#instVars : [
		'host'
	],
	#category : 'Rhizome-Soil',
	#package : 'Rhizome-Soil'
}

{ #category : 'accessing' }
RZSimpleDatabaseLocator >> host: aRZHost [ 
	host := aRZHost 
]

{ #category : 'as yet unclassified' }
RZSimpleDatabaseLocator >> pathForId: aString [ 
	^ host basePath / aString
]
