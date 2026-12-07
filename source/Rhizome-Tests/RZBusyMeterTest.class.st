"
How the busy value is worked out from readings the test hands over: a window of ten seconds takes no time here, because nothing waits - the clock is a variable that is moved by hand, and the processor source reads that same variable.

The request limit is 100 per second, so 500 requests in a window of ten seconds are half of it. Fifteen open databases are a tenth of the limit of 150, one point of the ten.
"
Class {
	#name : 'RZBusyMeterTest',
	#superclass : 'TestCase',
	#instVars : [
		'meter',
		'now',
		'idle',
		'databases',
		'requests',
		'rateMax'
	],
	#category : 'Rhizome-Tests',
	#package : 'Rhizome-Tests'
}

{ #category : 'running' }
RZBusyMeterTest >> closeWindowTakingSeconds: aNumber idleGrewBy: idleMicroseconds requestsGrewBy: aCount [
	"Move the readings on and close the window with them."

	now := now + (aNumber * 1000000).
	idle := idle + idleMicroseconds.
	requests := requests + aCount.
	^ meter measureAt: now
]

{ #category : 'running' }
RZBusyMeterTest >> closeWindowWithDatabases: aNumber [
	"A window of ten seconds in which nothing else moves: the processor was idle
	all of it."

	databases := aNumber.
	^ self closeWindowTakingSeconds: 10 idleGrewBy: 10000000 requestsGrewBy: 0
]

{ #category : 'running' }
RZBusyMeterTest >> setUp [
	"The first call, which only begins the first window."

	super setUp.
	now := 1000000000.
	idle := 5000000.
	databases := 0.
	requests := 0.
	rateMax := 100.
	meter := RZBusyMeter new.
	meter clock: [ now ].
	meter level: #databases read: [ databases ] limit: [ 150 ].
	meter rate: #requests read: [ requests ] limit: [ rateMax ].
	"What the VM would say: the idle microseconds since start, 0 for a VM that
	does not count them. The clock is the meter's own, so both see the same time."
	meter
		rate: #cpu
		read: [ idle > 0 ifTrue: [ meter clock value - idle ] ]
		limit: [ 1000000 ].
	self assert: (meter measureAt: now) isNil
]

{ #category : 'tests' }
RZBusyMeterTest >> testAGrowthOfNoIdleOnAnIdleCounterIsFullLoad [

	self
		assert: (self closeWindowTakingSeconds: 10 idleGrewBy: 0 requestsGrewBy: 0)
		equals: 10.
	self assert: (meter valueOf: #cpu) equals: 10
]

{ #category : 'tests' }
RZBusyMeterTest >> testAPartIsAFloatAndNeverAFraction [
	"Readings that do not come out even: the exact share is a Fraction, and a
	Fraction printed on a metrics page is not a number."

	meter level: #databases read: [ 2694790 ] limit: [ 10007071 ].
	self closeWindowWithDatabases: 0.
	self assert: (meter valueOf: #databases) isFloat.
	self assert: ((meter valueOf: #databases) closeTo: 2694790 / 10007071 * 10).
	self assert: (meter valueOf: #cpu) isFloat.
	self assert: meter value isInteger
]

{ #category : 'tests' }
RZBusyMeterTest >> testARateThatLostItsReadingStartsOverAfterwards [
	"A counter that answered nil has no reading to grow from in the next window: it
	drops out of that one as well, instead of growing from nothing."

	| available |
	available := true.
	meter rate: #requests read: [ available ifTrue: [ requests ] ] limit: [ 100 ].
	available := false.
	self closeWindowTakingSeconds: 10 idleGrewBy: 10000000 requestsGrewBy: 0.
	self assert: (meter valueOf: #requests) isNil.
	available := true.
	self closeWindowTakingSeconds: 10 idleGrewBy: 10000000 requestsGrewBy: 900.
	self assert: (meter valueOf: #requests) isNil.
	self closeWindowTakingSeconds: 10 idleGrewBy: 10000000 requestsGrewBy: 500.
	self assert: (meter valueOf: #requests) equals: 5
]

{ #category : 'tests' }
RZBusyMeterTest >> testARateThatLostItsReadingStartsOverAfterwards [
	"A counter that answered nil has no reading to grow from in the next window: it
	drops out of that one as well, instead of growing from nothing."

	| available |
	available := true.
	meter rate: #requests read: [ available ifTrue: [ requests ] ] limit: [ 100 ].
	available := false.
	self closeWindowTakingSeconds: 10 idleGrewBy: 10000000 requestsGrewBy: 0.
	self assert: (meter valueOf: #requests) isNil.
	available := true.
	self closeWindowTakingSeconds: 10 idleGrewBy: 10000000 requestsGrewBy: 900.
	self assert: (meter valueOf: #requests) isNil.
	self closeWindowTakingSeconds: 10 idleGrewBy: 10000000 requestsGrewBy: 500.
	self assert: (meter valueOf: #requests) equals: 5
]

{ #category : 'tests' }
RZBusyMeterTest >> testAReadingOfNilDropsTheSourceAndIsNotZero [
	"Every other source is at 0 here and the value is 0; the databases say nothing
	and drop out, and nothing is made of them."

	meter level: #databases read: [ nil ] limit: [ 150 ].
	self
		assert: (self closeWindowTakingSeconds: 10 idleGrewBy: 10000000 requestsGrewBy: 0)
		equals: 0.
	self assert: (meter valueOf: #databases) isNil.
	self assert: (meter valueOf: #requests) equals: 0
]

{ #category : 'tests' }
RZBusyMeterTest >> testAReadingOfNilDropsTheSourceAndIsNotZero [
	"Every other source is at 0 here and the value is 0; the databases say nothing
	and drop out, and nothing is made of them."

	requests := 500.
	meter measureAt: now + 1.
	meter level: #databases read: [ nil ] limit: [ 150 ].
	now := now + 10000000.
	idle := idle + 10000000.
	self assert: (meter measureAt: now) notNil.
	self assert: (meter valueOf: #databases) isNil.
	self assert: (meter valueOf: #requests) equals: 0
]

{ #category : 'tests' }
RZBusyMeterTest >> testASourceOfTheSameNameReplacesTheOldOne [

	meter level: #databases read: [ 15 ] limit: [ 150 ].
	self assert: (self closeWindowWithDatabases: 0) equals: 1.
	self assert: (meter valueOf: #databases) equals: 1
]

{ #category : 'tests' }
RZBusyMeterTest >> testAWindowOfNoTimeIsSkipped [

	self assert: (self closeWindowTakingSeconds: 0 idleGrewBy: 0 requestsGrewBy: 0) isNil.
	self assert: meter value isNil
]

{ #category : 'tests' }
RZBusyMeterTest >> testEachPartIsHeldToTen [

	databases := 600.
	self
		assert: (self closeWindowTakingSeconds: 10 idleGrewBy: -5 requestsGrewBy: 100000)
		equals: 10.
	self assert: (meter valueOf: #databases) equals: 10.
	self assert: (meter valueOf: #requests) equals: 10.
	self assert: (meter valueOf: #cpu) equals: 10
]

{ #category : 'tests' }
RZBusyMeterTest >> testEverySourceDroppingOutLeavesNoValue [

	meter removeSource: #databases.
	meter removeSource: #requests.
	idle := 0.
	self assert: (self closeWindowTakingSeconds: 10 idleGrewBy: 0 requestsGrewBy: 0) isNil.
	self assert: meter value isNil
]

{ #category : 'tests' }
RZBusyMeterTest >> testIdleThatGrewByMoreThanTheTimeIsNoLoad [
	"A rounding in the VM's count must not turn into a negative load."

	self
		assert: (self closeWindowTakingSeconds: 10 idleGrewBy: 11000000 requestsGrewBy: 0)
		equals: 0.
	self assert: (meter valueOf: #cpu) equals: 0
]

{ #category : 'tests' }
RZBusyMeterTest >> testIdleThatGrowsIsTheShareTheProcessorWasNotIdle [

	self
		assert: (self closeWindowTakingSeconds: 10 idleGrewBy: 7000000 requestsGrewBy: 0)
		equals: 3.
	self assert: ((meter valueOf: #cpu) closeTo: 3)
]

{ #category : 'tests' }
RZBusyMeterTest >> testLimitsAreReadAtEveryWindow [
	"The limit is a block, so a setting changed while the image runs counts at once."

	rateMax := 250.
	self
		assert: (self closeWindowTakingSeconds: 10 idleGrewBy: 10000000 requestsGrewBy: 500)
		equals: 2
]

{ #category : 'tests' }
RZBusyMeterTest >> testMeasureTakesTheTimeFromTheClock [

	now := now + 10000000.
	idle := idle + 10000000.
	requests := 500.
	self assert: meter measure equals: 5
]

{ #category : 'tests' }
RZBusyMeterTest >> testNoIdleSinceStartIsNotMeasuredAndNotFullLoad [
	"A VM that does not count says 0 for ever. That is not an idle counter that did
	not grow, and it must not read as a saturated image: the source drops out."

	| fresh |
	idle := 0.
	fresh := RZBusyMeter new.
	fresh clock: [ now ].
	fresh
		rate: #cpu
		read: [ idle > 0 ifTrue: [ now - idle ] ]
		limit: [ 1000000 ].
	fresh measureAt: now.
	now := now + 10000000.
	self assert: (fresh measureAt: now) isNil.
	self assert: (fresh valueOf: #cpu) isNil.
	fresh level: #databases read: [ 75 ] limit: [ 150 ].
	now := now + 10000000.
	self assert: (fresh measureAt: now) equals: 5.
	self assert: (fresh valueOf: #cpu) isNil
]

{ #category : 'tests' }
RZBusyMeterTest >> testOpenDatabasesAloneDecide [

	self assert: (self closeWindowWithDatabases: 75) equals: 5.
	self assert: (meter valueOf: #databases) equals: 5.
	self assert: (meter valueOf: #requests) equals: 0.
	self assert: (meter valueOf: #cpu) equals: 0
]

{ #category : 'tests' }
RZBusyMeterTest >> testTheFirstCallWorksNothingOut [

	self assert: meter value isNil.
	self assert: RZBusyMeter new value isNil.
	self assert: (meter valueOf: #databases) isNil
]

{ #category : 'tests' }
RZBusyMeterTest >> testTheLargestPartDecides [

	databases := 30.
	"cpu 3, databases 2, requests 5"
	self
		assert: (self closeWindowTakingSeconds: 10 idleGrewBy: 7000000 requestsGrewBy: 500)
		equals: 5
]

{ #category : 'tests' }
RZBusyMeterTest >> testTheProcessorIsASourceOfTheMeterFromTheStartAndCanBeLeftOut [
	"On a VM that counts idle time its part is between 0 and 10; on one that does
	not it is nil. Either way it is there to be taken away."

	| fresh |
	fresh := RZBusyMeter new.
	fresh measureAt: 0.
	fresh measureAt: 1000000.
	self assert: ((fresh valueOf: #cpu) isNil or: [ (fresh valueOf: #cpu) between: 0 and: 10 ]).
	fresh removeSource: #cpu.
	fresh measureAt: 2000000.
	self assert: (fresh valueOf: #cpu) isNil
]

{ #category : 'tests' }
RZBusyMeterTest >> testTheRateIsWhatTheCounterGrewByOverTheTimeThatPassed [

	self
		assert: (self closeWindowTakingSeconds: 20 idleGrewBy: 20000000 requestsGrewBy: 1000)
		equals: 5.
	self assert: (meter valueOf: #requests) equals: 5
]

{ #category : 'tests' }
RZBusyMeterTest >> testTheRequestRateAloneDecides [

	self
		assert: (self closeWindowTakingSeconds: 10 idleGrewBy: 10000000 requestsGrewBy: 500)
		equals: 5.
	self assert: (meter valueOf: #requests) equals: 5.
	self assert: (meter valueOf: #databases) equals: 0
]

{ #category : 'tests' }
RZBusyMeterTest >> testTheValueIsTheMeanOfTheLastThreeWindows [

	self assert: (self closeWindowWithDatabases: 150) equals: 10.
	self assert: (self closeWindowWithDatabases: 0) equals: 5.
	self assert: (self closeWindowWithDatabases: 0) equals: 3.
	"the first one drops out"
	self assert: (self closeWindowWithDatabases: 0) equals: 0
]
