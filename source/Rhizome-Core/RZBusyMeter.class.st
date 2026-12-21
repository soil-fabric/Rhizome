"
How loaded an image is, as one whole number from 0 (idle) to 10 (saturated), worked out from sources it knows nothing about.

Every source gives a share of its own limit - a hundred open databases of a limit of 150, requests at a fifth of the highest rate - and the shares of different units only become comparable as shares. The busy value is 10 times the largest share: it says how close the image is to its narrowest limit, not how much it does. Which source binds is what #valueOf: shows.

Rhizome knows no databases and no Zinc, so what is measured is handed in as blocks, one source per #level:read:limit: or #rate:read:limit: (see RZBusySource). The processor is the one source that is there from the start, as the rate #cpu: the clock minus the microseconds the VM says its idle process gave back, against a limit of a second per second unless #cpuMax says otherwise. A VM that does not count idle time says 0 for ever, and then the reading is nil and the source drops out - it is not measured, which is not an idle processor. The source can be replaced by naming it again (a test, a simulator) and taken away with #removeSource:.

The meter has no process of its own. Whoever owns it calls #measure on a timer, or #measureAt: with a time of their own; each call closes the window that began with the last one. The first call only starts the first window, and a call at which no time has passed is skipped, since there is no rate in no time. Time is in microseconds, and the clock the processor source reads is the clock of #measureAt: - #clock: sets both, so a test that moves the time moves them together.

The value that is answered is the mean of the last three windows, rounded, so one short burst does not move it far. A window in which every source dropped out has no value and does not count; with no window to go by there is no value: nil.
"
Class {
	#name : 'RZBusyMeter',
	#superclass : 'Object',
	#instVars : [
		'sources',
		'clock',
		'previousTime',
		'recent',
		'cpuMax'
	],
	#category : 'Rhizome-Core',
	#package : 'Rhizome-Core'
}

{ #category : 'private' }
RZBusyMeter >> addSource: aSource [
	self removeSource: aSource name.
	sources add: aSource
]

{ #category : 'accessing' }
RZBusyMeter >> clock [
	"What #measure takes the time from, a block answering microseconds."

	^ clock ifNil: [ clock := [ Time microsecondClockValue ] ]
]

{ #category : 'accessing' }
RZBusyMeter >> clock: aBlock [
	clock := aBlock
]

{ #category : 'accessing' }
RZBusyMeter >> cpuMax [
	"The limit of the processor source as a share of one core: 1 is a second of
	processor per second, 2 is two cores' worth. Read at every window."

	^ cpuMax ifNil: [ cpuMax := 1 ]
]

{ #category : 'accessing' }
RZBusyMeter >> cpuMax: aNumber [
	cpuMax := aNumber
]

{ #category : 'initialization' }
RZBusyMeter >> initialize [
	super initialize.
	sources := OrderedCollection new.
	recent := OrderedCollection new.
	self useIdleTimeOfTheVM
]

{ #category : 'sources' }
RZBusyMeter >> level: aName read: aReadBlock limit: aLimitBlock [
	"A source whose reading is the value itself, such as the number of open
	databases. A source of that name already there is replaced."

	self addSource: (RZBusySource
			 name: aName
			 isRate: false
			 read: aReadBlock
			 limit: aLimitBlock)
]

{ #category : 'running' }
RZBusyMeter >> measure [
	"Close the window at the time the clock says."

	^ self measureAt: self clock value
]

{ #category : 'running' }
RZBusyMeter >> measureAt: microseconds [
	"Close the window that began with the last call and begin the next at this one.
	Answers the value - the mean of the recent windows - or nil when nothing was
	worked out: this is the first call, or no time has passed."

	| elapsed shares |
	previousTime ifNil: [
		previousTime := microseconds.
		sources do: [ :each | each begin ].
		^ nil ].
	elapsed := microseconds - previousTime.
	elapsed <= 0 ifTrue: [ ^ nil ].
	shares := (sources collect: [ :each | each closeWindowOver: elapsed ])
		          select: [ :each | each notNil ].
	recent addLast: (shares isEmpty ifFalse: [ shares max * 10 ]).
	recent size > 3 ifTrue: [ recent removeFirst ].
	previousTime := microseconds.
	^ self value
]

{ #category : 'sources' }
RZBusyMeter >> rate: aName read: aReadBlock limit: aLimitBlock [
	"A source whose reading only grows, such as the requests served: what counts
	is what it grew by per second over the window, against the limit per second.
	A source of that name already there is replaced."

	self addSource: (RZBusySource
			 name: aName
			 isRate: true
			 read: aReadBlock
			 limit: aLimitBlock)
]

{ #category : 'sources' }
RZBusyMeter >> removeSource: aName [
	"Take a source away, the processor's included. Nothing happens for a name
	that is not there."

	sources removeAllSuchThat: [ :each | each name = aName ]
]

{ #category : 'initialization' }
RZBusyMeter >> useIdleTimeOfTheVM [
	"The processor as a source of the meter's own: its reading is the clock minus
	the idle microseconds the VM has counted since start, so its growth is the time
	the processor was working. 0 idle since start is a VM without the count."

	self
		rate: #cpu
		read: [
			| idle |
			idle := Smalltalk vm parameterAt: 16.
			idle > 0 ifTrue: [ self clock value - idle ] ]
		limit: [ self cpuMax * 1000000 ]
]

{ #category : 'accessing' }
RZBusyMeter >> value [
	"The whole number to give out, 0 to 10: the mean of the last three windows,
	rounded. Nil while no window has a value."

	| values |
	values := recent select: [ :each | each notNil ].
	values ifEmpty: [ ^ nil ].
	^ (values sum / values size) rounded
]

{ #category : 'accessing' }
RZBusyMeter >> valueOf: aName [
	"What that source made of the last window, 0 to 10 as a Float - never a
	Fraction, which is not a number a metrics page can print - or nil when it
	dropped out of it, has not been through one, or is not a source here."

	^ (sources detect: [ :each | each name = aName ] ifNone: [ ^ nil ]) share
		  ifNotNil: [ :share | (share * 10) asFloat ]
]
