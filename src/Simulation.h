// Only used by the test executable. No real input, focus changes or sends.
static NSString *testApp;
static int clicks,recording;
static BOOL held,interruption;
static double clockTime;
static NSDictionary *fakeApp;
#define leftControl() held
#define mic() recording
#define now() clockTime
#define interrupted() interruption
#define AXUIElementPerformAction(a,b) (clicks++,kAXErrorSuccess)
#define AXUIElementSetAttributeValue(a,b,c) kAXErrorFailure
#define CGEventPostToPid(pid,event) abort()
