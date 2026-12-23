// Copyright 2018 Google LLC
//
// Licensed under the Apache License, Version 2.0 (the "License");
// you may not use this file except in compliance with the License.
// You may obtain a copy of the License at
//
//      http://www.apache.org/licenses/LICENSE-2.0
//
// Unless required by applicable law or agreed to in writing, software
// distributed under the License is distributed on an "AS IS" BASIS,
// WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
// See the License for the specific language governing permissions and
// limitations under the License.

#import "GoogleUtilities/AppDelegateSwizzler/Internal/GULAppDelegateSwizzler_Private.h"
#import "GoogleUtilities/AppDelegateSwizzler/Public/GoogleUtilities/GULAppDelegateSwizzler.h"

#import <XCTest/XCTest.h>
#import <objc/runtime.h>

#if (defined(__IPHONE_9_0) && (__IPHONE_OS_VERSION_MAX_ALLOWED >= __IPHONE_9_0))
#define SDK_HAS_USERACTIVITY 1
#endif

/** Plist key that allows Firebase developers to disable App Delegate Proxying.  Source of truth is
 *  the GULAppDelegateSwizzler class.
 */
static NSString *const kGULFirebaseAppDelegateProxyEnabledPlistKey =
    @"FirebaseAppDelegateProxyEnabled";

/** Plist key that allows non-Firebase developers to disable App Delegate Proxying.  Source of truth
 *  is the GULAppDelegateSwizzler class.
 */
static NSString *const kGULGoogleAppDelegateProxyEnabledPlistKey =
    @"GoogleUtilitiesAppDelegateProxyEnabled";

#pragma mark - GULTestAppDelegate

/** This class conforms to the application delegate protocol and is there to be able to test the
 *  App Delegate Swizzler's behavior.
 */
@interface GULTestAppDelegate : NSObject <GULApplicationDelegate> {
 @public  // Because we want to access the ivars from outside the class like obj->ivar for testing.
  /** YES if the application:openURL:options: was called on an instance, NO otherwise. */
  BOOL _isOpenURLOptionsMethodCalled;

  /** Contains the backgroundSessionID that was passed to the
   *  application:handleEventsForBackgroundURLSession:completionHandler: method.
   */
  NSString *_backgroundSessionID;

  /** YES if init was called. Used for memory layout testing after isa swizzling. */
  BOOL _isInitialized;

  /** An arbitrary number. Used for memory layout testing after isa swizzling. */
  int _arbitraryNumber;
}

/** A URL property that is set by the app delegate methods, which is then used to verify if the app
 *  delegate methods were properly called.
 */
@property(nonatomic, strong) NSURL *url;
@property(nonatomic, strong) NSDictionary<NSString *, id> *openURLOptions;
@property(nonatomic, strong) NSString *openURLSourceApplication;

@property(nonatomic, strong) NSUserActivity *userActivity;

@property(nonatomic, strong) NSData *remoteNotificationsDeviceToken;
@property(nonatomic, strong) NSError *failToRegisterForRemoteNotificationsError;
@property(nonatomic, strong) NSDictionary *remoteNotification;
@property(nonatomic, copy) void (^backgroundSessionCompletionHandler)(void);

#if TARGET_OS_IOS || TARGET_OS_TV
@property(nonatomic, copy) void (^remoteNotificationCompletionHandler)(UIBackgroundFetchResult);
#endif  // TARGET_OS_IOS || TARGET_OS_TV

/**
 * The application is set each time a GULApplicationDelegate method is called
 */
@property(nonatomic, weak) GULApplication *application;

@end

@implementation GULTestAppDelegate

// TODO: The static BOOLs below being accurate is dependent on the runtime loading
// GULTestAppDelegate before GULAppDelegateSwizzlerTest. It works, but it might be a good idea to
// figure a way to make this more deterministic.

/** YES if GULTestAppDelegate responds to application:openURL:options:, NO otherwise. */
static BOOL gRespondsToOpenURLHandler_iOS9;

/** YES if GULTestAppDelegate responds to application:continueUserActivity:restorationHandler:, NO
 *  otherwise.
 */
static BOOL gRespondsToContinueUserActivity;

/** YES if GULTestAppDelegate responds to
 *  application:handleEventsForBackgroundURLSession:completionHandler:, NO otherwise.
 */
static BOOL gRespondsToHandleBackgroundSession;

+ (void)load {
#pragma clang diagnostic push
#pragma clang diagnostic ignored "-Wdeprecated-declarations"

  gRespondsToOpenURLHandler_iOS9 =
      [self instancesRespondToSelector:@selector(application:openURL:options:)];
  gRespondsToHandleBackgroundSession =
      [self instancesRespondToSelector:
                @selector(application:handleEventsForBackgroundURLSession:completionHandler:)];
  gRespondsToContinueUserActivity = [self
      instancesRespondToSelector:@selector(application:continueUserActivity:restorationHandler:)];
#pragma clang diagnostic pop
}

- (instancetype)init {
  self = [super init];
  if (self) {
    _isOpenURLOptionsMethodCalled = NO;
    _isInitialized = YES;
    _arbitraryNumber = 123456789;
    _backgroundSessionID = @"randomSessionID";
    _url = nil;
  }
  return self;
}

- (BOOL)application:(GULApplication *)app
            openURL:(NSURL *)url
            options:(NSDictionary<NSString *, id> *)options {
  self.application = app;
  self.url = url;
  self.openURLOptions = options;
  _isOpenURLOptionsMethodCalled = YES;
  return NO;
}

- (BOOL)application:(GULApplication *)application
    continueUserActivity:(NSUserActivity *)userActivity
      restorationHandler:(void (^)(NSArray<id<GULUserActivityRestoring>> *__nullable
                                       restorableObjects))restorationHandler {
  self.application = application;
  self.userActivity = userActivity;
  return NO;
}

- (void)application:(GULApplication *)application
    handleEventsForBackgroundURLSession:(nonnull NSString *)identifier
                      completionHandler:(nonnull void (^)(void))completionHandler {
  self.application = application;
  _backgroundSessionID = identifier;
  self.backgroundSessionCompletionHandler = completionHandler;
}

- (void)application:(GULApplication *)application
    didRegisterForRemoteNotificationsWithDeviceToken:(NSData *)deviceToken {
  self.application = application;
  self.remoteNotificationsDeviceToken = deviceToken;
}

- (void)application:(GULApplication *)application
    didFailToRegisterForRemoteNotificationsWithError:(NSError *)error {
  self.application = application;
  self.failToRegisterForRemoteNotificationsError = error;
}

#pragma clang diagnostic push
#pragma clang diagnostic ignored "-Wdeprecated-implementations"
- (void)application:(GULApplication *)application
    didReceiveRemoteNotification:(NSDictionary *)userInfo {
  self.application = application;
  self.remoteNotification = userInfo;
}
#pragma clang diagnostic pop

#if TARGET_OS_IOS || TARGET_OS_TV

- (void)application:(GULApplication *)application
    didReceiveRemoteNotification:(NSDictionary *)userInfo
          fetchCompletionHandler:(void (^)(UIBackgroundFetchResult))completionHandler {
  self.application = application;
  self.remoteNotification = userInfo;
  self.remoteNotificationCompletionHandler = completionHandler;
}

#endif  // TARGET_OS_IOS || TARGET_OS_TV

// These are methods to test whether changing the class still maintains behavior that the app
// delegate proxy shouldn't have modified.

- (NSString *)someArbitraryMethod {
  return @"blabla";
}

+ (int)someNumber {
  return 890;
}

@end

@interface GULEmptyTestAppDelegate : NSObject <GULApplicationDelegate>
@end

@implementation GULEmptyTestAppDelegate
@end

#pragma mark - Interceptor class

/** This is a class used to test whether interceptors work with the App Delegate Swizzler. */
@interface GULTestInterceptorAppDelegate : NSObject <GULApplicationDelegate>

/** URL sent to application:openURL:options:. */
@property(nonatomic, copy) NSURL *URLForIOS9;

/** The NSUserActivity sent to application:continueUserActivity:restorationHandler:. */
@property(nonatomic, copy) NSUserActivity *userActivity;

@end

@implementation GULTestInterceptorAppDelegate

- (BOOL)application:(GULApplication *)app
            openURL:(NSURL *)url
            options:(NSDictionary<NSString *, id> *)options {
  _URLForIOS9 = [url copy];
  return YES;
}

#if SDK_HAS_USERACTIVITY

- (BOOL)application:(GULApplication *)application
    continueUserActivity:(NSUserActivity *)userActivity
      restorationHandler:(void (^)(NSArray<id<UIUserActivityRestoring>> *__nullable
                                       restorableObjects))restorationHandler {
  _userActivity = userActivity;
  return YES;
}

#endif  // SDK_HAS_USERACTIVITY

@end

/** An App Delegate that returns YES from the selectors that have a return value. */
@interface GULReturningTestAppDelegate : NSObject <GULApplicationDelegate>
@end

@implementation GULReturningTestAppDelegate

- (BOOL)application:(GULApplication *)app
            openURL:(NSURL *)url
            options:(NSDictionary<NSString *, id> *)options {
  return YES;
}

- (BOOL)application:(GULApplication *)application
    continueUserActivity:(NSUserActivity *)userActivity
      restorationHandler:(void (^)(NSArray<id<GULUserActivityRestoring>> *__nullable
                                       restorableObjects))restorationHandler {
  return YES;
}

@end

/** An App Delegate shaped like the one SwiftUI installs for UIApplicationDelegateAdaptor: it
 *  implements a handful of selectors itself and forwards the rest to the app's own delegate.
 */
@interface GULForwardingTestAppDelegate : NSObject <GULApplicationDelegate>

/** The delegate every non-implemented selector is forwarded to. */
@property(nonatomic, strong) NSObject<GULApplicationDelegate> *forwardingTarget;

- (instancetype)initWithForwardingTarget:(NSObject<GULApplicationDelegate> *)forwardingTarget;

@end

@implementation GULForwardingTestAppDelegate

- (instancetype)init {
  return [self initWithForwardingTarget:[[GULTestAppDelegate alloc] init]];
}

- (instancetype)initWithForwardingTarget:(NSObject<GULApplicationDelegate> *)forwardingTarget {
  self = [super init];
  if (self) {
    _forwardingTarget = forwardingTarget;
  }
  return self;
}

- (BOOL)respondsToSelector:(SEL)aSelector {
  return
      [super respondsToSelector:aSelector] || [self.forwardingTarget respondsToSelector:aSelector];
}

- (id)forwardingTargetForSelector:(SEL)aSelector {
  if ([self.forwardingTarget respondsToSelector:aSelector]) {
    return self.forwardingTarget;
  }
  return [super forwardingTargetForSelector:aSelector];
}

@end

/** Like the App Delegate SwiftUI installs, reports only the selectors that its own class or its
 *  forwarding target implement. Unlike NSObject, it doesn't report the methods of a subclass that
 *  the object's class was changed to.
 */
@interface GULSelectiveRespondsTestAppDelegate : GULForwardingTestAppDelegate
@end

@implementation GULSelectiveRespondsTestAppDelegate

- (BOOL)respondsToSelector:(SEL)aSelector {
  return [GULSelectiveRespondsTestAppDelegate instancesRespondToSelector:aSelector] ||
         [self.forwardingTarget respondsToSelector:aSelector];
}

@end

/** Implements a remote notification method but overrides -respondsToSelector: to return NO for it.
 */
@interface GULHidingTestAppDelegate : GULTestAppDelegate
@end

@implementation GULHidingTestAppDelegate

- (BOOL)respondsToSelector:(SEL)aSelector {
  if (aSelector == @selector(application:didRegisterForRemoteNotificationsWithDeviceToken:)) {
    return NO;
  }
  return [super respondsToSelector:aSelector];
}

@end

/** Target used by GULUnconditionalForwardingTestAppDelegate. Like FlutterPluginAppLifeCycleDelegate
 *  when no plugin handles a notification, it implements the remote notification methods without
 *  calling the completion handler.
 */
@interface GULSilentRemoteNotificationTarget : NSObject <GULApplicationDelegate>
@property(nonatomic) BOOL didRegisterCalled;
@property(nonatomic) BOOL didReceiveCalled;
@end

@implementation GULSilentRemoteNotificationTarget

- (void)application:(GULApplication *)application
    didRegisterForRemoteNotificationsWithDeviceToken:(NSData *)deviceToken {
  self.didRegisterCalled = YES;
}

#if TARGET_OS_IOS || TARGET_OS_TV
- (void)application:(GULApplication *)application
    didReceiveRemoteNotification:(NSDictionary *)userInfo
          fetchCompletionHandler:(void (^)(UIBackgroundFetchResult))completionHandler {
  self.didReceiveCalled = YES;
  // Deliberately does not invoke completionHandler, matching FlutterPluginAppLifeCycleDelegate when
  // no registered plugin handles the selector.
}
#endif  // TARGET_OS_IOS || TARGET_OS_TV

@end

/** Models FlutterAppDelegate's dynamic forwarding: does not statically implement the remote
 *  notification methods, returns YES/NO from -respondsToSelector: depending on reportsSelector, yet
 *  unconditionally returns its forwarding target from -forwardingTargetForSelector:.
 */
@interface GULUnconditionalForwardingTestAppDelegate : NSObject <GULApplicationDelegate>
@property(nonatomic, strong) GULSilentRemoteNotificationTarget *forwardingTarget;
@property(nonatomic) BOOL reportsSelector;
@property(nonatomic) BOOL forwardingTargetQueried;
@end

@implementation GULUnconditionalForwardingTestAppDelegate

- (instancetype)init {
  self = [super init];
  if (self) {
    _forwardingTarget = [[GULSilentRemoteNotificationTarget alloc] init];
  }
  return self;
}

- (BOOL)isDynamicSelector:(SEL)aSelector {
  if (aSelector == @selector(application:didRegisterForRemoteNotificationsWithDeviceToken:)) {
    return YES;
  }
#if TARGET_OS_IOS || TARGET_OS_TV
  if (aSelector == @selector(application:didReceiveRemoteNotification:fetchCompletionHandler:)) {
    return YES;
  }
#endif  // TARGET_OS_IOS || TARGET_OS_TV
  return NO;
}

- (BOOL)respondsToSelector:(SEL)aSelector {
  if ([self isDynamicSelector:aSelector]) {
    return self.reportsSelector;
  }
  return [super respondsToSelector:aSelector];
}

- (id)forwardingTargetForSelector:(SEL)aSelector {
  if ([self isDynamicSelector:aSelector]) {
    self.forwardingTargetQueried = YES;
    return self.forwardingTarget;
  }
  return [super forwardingTargetForSelector:aSelector];
}

@end

/** Overrides -respondsToSelector: and counts +resolveInstanceMethod: invocations for a probe
 *  selector, to verify that -proxy_respondsToSelector: does not trigger dynamic method resolution.
 */
@interface GULResolveCountingTestAppDelegate : NSObject <GULApplicationDelegate>
+ (NSInteger)resolveCountForArbitraryMethod;
+ (void)resetResolveCount;
@end

@implementation GULResolveCountingTestAppDelegate

static NSInteger gResolveCountForArbitraryMethod = 0;

+ (NSInteger)resolveCountForArbitraryMethod {
  return gResolveCountForArbitraryMethod;
}

+ (void)resetResolveCount {
  gResolveCountForArbitraryMethod = 0;
}

+ (BOOL)resolveInstanceMethod:(SEL)sel {
  if (sel == @selector(someArbitraryMethod)) {
    gResolveCountForArbitraryMethod++;
  }
  return [super resolveInstanceMethod:sel];
}

- (BOOL)respondsToSelector:(SEL)aSelector {
  if (aSelector == @selector(someArbitraryMethod)) {
    return NO;
  }
  return [GULResolveCountingTestAppDelegate instancesRespondToSelector:aSelector];
}

@end

@interface GULFakeApplication : NSObject
@property(nonatomic, strong) id<GULApplicationDelegate> delegate;
@end

@implementation GULFakeApplication
@end

static GULFakeApplication *gFakeApplication;

@interface GULApplication (FakeShared)
+ (GULApplication *)gul_fakeSharedApplication;
@end

@implementation GULApplication (FakeShared)
+ (GULApplication *)gul_fakeSharedApplication {
  return (GULApplication *)gFakeApplication;
}
@end

static NSDictionary *gAppFakeInfoDictionary;

@interface NSBundle (AppFakeInfoDictionary)
- (NSDictionary *)gul_app_fakeInfoDictionary;
@end
@implementation NSBundle (AppFakeInfoDictionary)
- (NSDictionary *)gul_app_fakeInfoDictionary {
  if (gAppFakeInfoDictionary) return gAppFakeInfoDictionary;
  return [self gul_app_fakeInfoDictionary];
}
@end

@interface GULFakeAppDelegateInterceptor : NSObject <GULApplicationDelegate>
@property(nonatomic) BOOL shouldReturnYES;
@property(nonatomic) BOOL isApplicationOpenURLOptionsCalled;
@property(nonatomic) BOOL isApplicationHandleEventsForBackgroundURLSessionCalled;
@property(nonatomic) BOOL isApplicationContinueUserActivityCalled;
@property(nonatomic) BOOL isApplicationDidRegisterForRemoteNotificationsCalled;
@property(nonatomic) BOOL isApplicationDidFailToRegisterForRemoteNotificationsCalled;
@property(nonatomic) BOOL isApplicationDidReceiveRemoteNotificationWithCompletionCalled;
@property(nonatomic, strong) dispatch_queue_t syncQueue;
#if (TARGET_OS_IOS || TARGET_OS_TV) && !TARGET_OS_MACCATALYST
@property(nonatomic, copy) void (^onDidReceiveRemoteNotificationWithCompletion)
    (NSDictionary *userInfo, void (^completionHandler)(UIBackgroundFetchResult));
#endif
@end

@implementation GULFakeAppDelegateInterceptor

- (instancetype)init {
  self = [super init];
  if (self) {
    _syncQueue = dispatch_queue_create("GULFakeAppDelegateInterceptor", DISPATCH_QUEUE_SERIAL);
  }
  return self;
}

#if TARGET_OS_IOS || TARGET_OS_TV
- (BOOL)application:(GULApplication *)app
            openURL:(NSURL *)url
            options:(NSDictionary<NSString *, id> *)options {
  dispatch_sync(_syncQueue, ^{
    self->_isApplicationOpenURLOptionsCalled = YES;
  });
  return self.shouldReturnYES;
}

- (void)application:(GULApplication *)application
    handleEventsForBackgroundURLSession:(nonnull NSString *)identifier
                      completionHandler:(nonnull void (^)(void))completionHandler {
  dispatch_sync(_syncQueue, ^{
    self->_isApplicationHandleEventsForBackgroundURLSessionCalled = YES;
  });
}
#endif

#if SDK_HAS_USERACTIVITY
- (BOOL)application:(GULApplication *)application
    continueUserActivity:(NSUserActivity *)userActivity
      restorationHandler:(void (^)(NSArray<id<GULUserActivityRestoring>> *__nullable
                                       restorableObjects))restorationHandler {
  dispatch_sync(_syncQueue, ^{
    self->_isApplicationContinueUserActivityCalled = YES;
  });
  return self.shouldReturnYES;
}
#endif

- (void)application:(GULApplication *)application
    didRegisterForRemoteNotificationsWithDeviceToken:(NSData *)deviceToken {
  dispatch_sync(_syncQueue, ^{
    self->_isApplicationDidRegisterForRemoteNotificationsCalled = YES;
  });
}

- (void)application:(GULApplication *)application
    didFailToRegisterForRemoteNotificationsWithError:(NSError *)error {
  dispatch_sync(_syncQueue, ^{
    self->_isApplicationDidFailToRegisterForRemoteNotificationsCalled = YES;
  });
}

#if (TARGET_OS_IOS || TARGET_OS_TV) && !TARGET_OS_MACCATALYST
- (void)application:(GULApplication *)application
    didReceiveRemoteNotification:(NSDictionary *)userInfo
          fetchCompletionHandler:(void (^)(UIBackgroundFetchResult))completionHandler {
  dispatch_sync(_syncQueue, ^{
    self->_isApplicationDidReceiveRemoteNotificationWithCompletionCalled = YES;
  });
  if (self.onDidReceiveRemoteNotificationWithCompletion) {
    self.onDidReceiveRemoteNotificationWithCompletion(userInfo, completionHandler);
  }
}
#endif

@end

@interface GULAppDelegateSwizzlerTest : XCTestCase
@end

@implementation GULAppDelegateSwizzlerTest

- (void)setUp {
  [super setUp];
  gFakeApplication = [[GULFakeApplication alloc] init];
  Method originalMethod =
      class_getClassMethod([GULApplication class], @selector(sharedApplication));
  Method swizzledMethod =
      class_getClassMethod([GULApplication class], @selector(gul_fakeSharedApplication));
  method_exchangeImplementations(originalMethod, swizzledMethod);

  Method originalBundleMethod =
      class_getInstanceMethod([NSBundle class], @selector(infoDictionary));
  Method swizzledBundleMethod =
      class_getInstanceMethod([NSBundle class], @selector(gul_app_fakeInfoDictionary));
  method_exchangeImplementations(originalBundleMethod, swizzledBundleMethod);
}

- (void)tearDown {
  [GULAppDelegateSwizzler clearInterceptors];
  [GULAppDelegateSwizzler resetProxyOriginalDelegateOnceToken];
  Method originalMethod =
      class_getClassMethod([GULApplication class], @selector(sharedApplication));
  Method swizzledMethod =
      class_getClassMethod([GULApplication class], @selector(gul_fakeSharedApplication));
  method_exchangeImplementations(originalMethod, swizzledMethod);
  gFakeApplication = nil;

  Method originalBundleMethod =
      class_getInstanceMethod([NSBundle class], @selector(infoDictionary));
  Method swizzledBundleMethod =
      class_getInstanceMethod([NSBundle class], @selector(gul_app_fakeInfoDictionary));
  method_exchangeImplementations(originalBundleMethod, swizzledBundleMethod);
  gAppFakeInfoDictionary = nil;

  [super tearDown];
}

- (void)testNotAppDelegateIsNotSwizzled {
  NSObject *notAppDelegate = [[NSObject alloc] init];
  [GULApplication sharedApplication].delegate = (id<GULApplicationDelegate>)notAppDelegate;
  [GULAppDelegateSwizzler proxyOriginalDelegate];
  XCTAssertEqualObjects(NSStringFromClass([notAppDelegate class]), @"NSObject");
}

/** Tests proxying an object that responds to application delegate protocol and makes sure that
 *  it is isa swizzled and that the object after proxying responds to the expected methods
 *  and doesn't have its ivars modified.
 */
- (void)testProxyAppDelegate {
  GULTestAppDelegate *realAppDelegate = [[GULTestAppDelegate alloc] init];
  [GULApplication sharedApplication].delegate = realAppDelegate;
  size_t sizeBefore = class_getInstanceSize([GULTestAppDelegate class]);

  Class realAppDelegateClassBefore = [realAppDelegate class];

  // Create the proxy.
  [GULAppDelegateSwizzler proxyOriginalDelegate];

  XCTAssertTrue([realAppDelegate isKindOfClass:[GULTestAppDelegate class]]);

  NSString *newClassName = NSStringFromClass([realAppDelegate class]);
  XCTAssertTrue([newClassName hasPrefix:@"GUL_"]);
  // It is no longer GULTestAppDelegate class instance.
  XCTAssertFalse([realAppDelegate isMemberOfClass:[GULTestAppDelegate class]]);

  size_t sizeAfter = class_getInstanceSize([realAppDelegate class]);

  // Class size must stay the same.
  XCTAssertEqual(sizeBefore, sizeAfter);

  XCTAssertTrue([realAppDelegate
      respondsToSelector:@selector(application:continueUserActivity:restorationHandler:)]);
  XCTAssertTrue([realAppDelegate
      respondsToSelector:@selector(application:didRegisterForRemoteNotificationsWithDeviceToken:)]);
  XCTAssertTrue([realAppDelegate
      respondsToSelector:@selector(application:didFailToRegisterForRemoteNotificationsWithError:)]);
  XCTAssertTrue(
      [realAppDelegate respondsToSelector:@selector(application:didReceiveRemoteNotification:)]);
#if TARGET_OS_IOS || TARGET_OS_TV
  XCTAssertTrue([realAppDelegate respondsToSelector:@selector(application:openURL:options:)]);
  XCTAssertTrue([realAppDelegate
      respondsToSelector:@selector(
                             application:handleEventsForBackgroundURLSession:completionHandler:)]);
  XCTAssertTrue([realAppDelegate
      respondsToSelector:@selector(
                             application:didReceiveRemoteNotification:fetchCompletionHandler:)]);
#endif  // TARGET_OS_IOS || TARGET_OS_TV

  // Make sure that the class has changed.
  XCTAssertNotEqualObjects([realAppDelegate class], realAppDelegateClassBefore);

  // Make sure that the ivars are not changed in memory as the subclass is created. Directly
  // accessing the ivars should not crash.
  XCTAssertEqual(realAppDelegate->_arbitraryNumber, 123456789);
  XCTAssertEqual(realAppDelegate->_isInitialized, 1);
  XCTAssertFalse(realAppDelegate->_isOpenURLOptionsMethodCalled);
  XCTAssertEqualObjects(realAppDelegate->_backgroundSessionID, @"randomSessionID");
}

- (void)testProxyEmptyAppDelegate {
  GULEmptyTestAppDelegate *realAppDelegate = [[GULEmptyTestAppDelegate alloc] init];
  [GULApplication sharedApplication].delegate = realAppDelegate;
  size_t sizeBefore = class_getInstanceSize([GULEmptyTestAppDelegate class]);

  Class realAppDelegateClassBefore = [realAppDelegate class];

  // Create the proxy.
  [GULAppDelegateSwizzler proxyOriginalDelegate];

  XCTAssertTrue([realAppDelegate isKindOfClass:[GULEmptyTestAppDelegate class]]);

  NSString *newClassName = NSStringFromClass([realAppDelegate class]);
  XCTAssertTrue([newClassName hasPrefix:@"GUL_"]);
  // It is no longer GULTestAppDelegate class instance.
  XCTAssertFalse([realAppDelegate isMemberOfClass:[GULEmptyTestAppDelegate class]]);

  size_t sizeAfter = class_getInstanceSize([realAppDelegate class]);

  // Class size must stay the same.
  XCTAssertEqual(sizeBefore, sizeAfter);

  XCTAssertTrue([realAppDelegate
      respondsToSelector:@selector(application:continueUserActivity:restorationHandler:)]);
  // Remote notifications methods should be added only by
  // -proxyOriginalDelegateIncludingAPNSMethods
  XCTAssertFalse([realAppDelegate
      respondsToSelector:@selector(application:didRegisterForRemoteNotificationsWithDeviceToken:)]);
  XCTAssertFalse([realAppDelegate
      respondsToSelector:@selector(application:didFailToRegisterForRemoteNotificationsWithError:)]);
  XCTAssertFalse(
      [realAppDelegate respondsToSelector:@selector(application:didReceiveRemoteNotification:)]);
#if TARGET_OS_IOS || TARGET_OS_TV
  // The implementation should not be added if there is no original implementation
  XCTAssertFalse([realAppDelegate respondsToSelector:@selector(application:openURL:options:)]);
  XCTAssertTrue([realAppDelegate
      respondsToSelector:@selector(
                             application:handleEventsForBackgroundURLSession:completionHandler:)]);
  XCTAssertFalse([realAppDelegate
      respondsToSelector:@selector(
                             application:didReceiveRemoteNotification:fetchCompletionHandler:)]);
#endif  // TARGET_OS_IOS || TARGET_OS_TV

  // Make sure that the class has changed.
  XCTAssertNotEqualObjects([realAppDelegate class], realAppDelegateClassBefore);
}

- (void)testProxyRemoteNotificationsMethodsEmptyAppDelegate {
  GULEmptyTestAppDelegate *realAppDelegate = [[GULEmptyTestAppDelegate alloc] init];
  [GULApplication sharedApplication].delegate = realAppDelegate;
  size_t sizeBefore = class_getInstanceSize([GULEmptyTestAppDelegate class]);

  Class realAppDelegateClassBefore = [realAppDelegate class];

  // Create the proxy.
  [GULAppDelegateSwizzler proxyOriginalDelegateIncludingAPNSMethods];

  XCTAssertTrue([realAppDelegate isKindOfClass:[GULEmptyTestAppDelegate class]]);

  NSString *newClassName = NSStringFromClass([realAppDelegate class]);
  XCTAssertTrue([newClassName hasPrefix:@"GUL_"]);
  // It is no longer GULTestAppDelegate class instance.
  XCTAssertFalse([realAppDelegate isMemberOfClass:[GULEmptyTestAppDelegate class]]);

  size_t sizeAfter = class_getInstanceSize([realAppDelegate class]);

  // Class size must stay the same.
  XCTAssertEqual(sizeBefore, sizeAfter);

  XCTAssertTrue([realAppDelegate
      respondsToSelector:@selector(application:continueUserActivity:restorationHandler:)]);

  // Remote notifications methods should be added only by
  // -proxyOriginalDelegateIncludingAPNSMethods
  XCTAssertTrue([realAppDelegate
      respondsToSelector:@selector(application:didRegisterForRemoteNotificationsWithDeviceToken:)]);
  XCTAssertTrue([realAppDelegate
      respondsToSelector:@selector(application:didFailToRegisterForRemoteNotificationsWithError:)]);

#if TARGET_OS_IOS || TARGET_OS_TV || TARGET_OS_VISION
  // The implementation should not be added if there is no original implementation
  XCTAssertFalse([realAppDelegate respondsToSelector:@selector(application:openURL:options:)]);

  XCTAssertTrue([realAppDelegate
      respondsToSelector:@selector(
                             application:handleEventsForBackgroundURLSession:completionHandler:)]);

  XCTAssertTrue([realAppDelegate
      respondsToSelector:@selector(
                             application:didReceiveRemoteNotification:fetchCompletionHandler:)]);

#endif  // TARGET_OS_IOS || TARGET_OS_TV || TARGET_OS_VISION

  // Make sure that the class has changed.
  XCTAssertNotEqualObjects([realAppDelegate class], realAppDelegateClassBefore);
}

- (void)testProxyRemoteNotificationsMethodsEmptyAppDelegateAfterInitialProxy {
  GULEmptyTestAppDelegate *realAppDelegate = [[GULEmptyTestAppDelegate alloc] init];
  [GULApplication sharedApplication].delegate = realAppDelegate;
  size_t sizeBefore = class_getInstanceSize([GULEmptyTestAppDelegate class]);

  Class realAppDelegateClassBefore = [realAppDelegate class];

  // Create the proxy.
  [GULAppDelegateSwizzler proxyOriginalDelegate];

  XCTAssertTrue([realAppDelegate isKindOfClass:[GULEmptyTestAppDelegate class]]);

  NSString *newClassName = NSStringFromClass([realAppDelegate class]);
  XCTAssertTrue([newClassName hasPrefix:@"GUL_"]);
  // It is no longer GULTestAppDelegate class instance.
  XCTAssertFalse([realAppDelegate isMemberOfClass:[GULEmptyTestAppDelegate class]]);

  size_t sizeAfter = class_getInstanceSize([realAppDelegate class]);

  // Class size must stay the same.
  XCTAssertEqual(sizeBefore, sizeAfter);

  XCTAssertTrue([realAppDelegate
      respondsToSelector:@selector(application:continueUserActivity:restorationHandler:)]);
  // Proxy remote notifications methods
  [GULAppDelegateSwizzler proxyOriginalDelegateIncludingAPNSMethods];

  XCTAssertTrue([realAppDelegate
      respondsToSelector:@selector(application:didRegisterForRemoteNotificationsWithDeviceToken:)]);
  XCTAssertTrue([realAppDelegate
      respondsToSelector:@selector(application:didFailToRegisterForRemoteNotificationsWithError:)]);

#if TARGET_OS_IOS || TARGET_OS_TV || TARGET_OS_VISION
  // The implementation should not be added if there is no original implementation
  XCTAssertFalse([realAppDelegate respondsToSelector:@selector(application:openURL:options:)]);
  XCTAssertTrue([realAppDelegate
      respondsToSelector:@selector(
                             application:handleEventsForBackgroundURLSession:completionHandler:)]);

  XCTAssertTrue([realAppDelegate
      respondsToSelector:@selector(
                             application:didReceiveRemoteNotification:fetchCompletionHandler:)]);
#endif  // TARGET_OS_IOS || TARGET_OS_TV || TARGET_OS_VISION

  // Make sure that the class has changed.
  XCTAssertNotEqualObjects([realAppDelegate class], realAppDelegateClassBefore);
}

#pragma mark - Proxying before the App Delegate exists

#if !TARGET_OS_WATCH
- (void)postAppDidFinishLaunchingNotification {
#if TARGET_OS_OSX
  NSNotificationName name = NSApplicationDidFinishLaunchingNotification;
#else
  NSNotificationName name = UIApplicationDidFinishLaunchingNotification;
#endif  // TARGET_OS_OSX
  [[NSNotificationCenter defaultCenter] postNotificationName:name object:nil];
}

/** A SwiftUI app can configure Firebase in its `App` initializer, before the App Delegate is set.
 *  Proxying should wait for the app to finish launching instead of giving up.
 */
- (void)testProxyIsDeferredUntilAppDidFinishLaunching {
  gFakeApplication.delegate = nil;
  [GULAppDelegateSwizzler proxyOriginalDelegateIncludingAPNSMethods];

  GULEmptyTestAppDelegate *realAppDelegate = [[GULEmptyTestAppDelegate alloc] init];
  gFakeApplication.delegate = realAppDelegate;
  XCTAssertTrue([realAppDelegate isMemberOfClass:[GULEmptyTestAppDelegate class]]);

  [self postAppDidFinishLaunchingNotification];

  XCTAssertTrue([NSStringFromClass([realAppDelegate class]) hasPrefix:@"GUL_"]);
  XCTAssertTrue([realAppDelegate
      respondsToSelector:@selector(application:didRegisterForRemoteNotificationsWithDeviceToken:)]);
  XCTAssertTrue([realAppDelegate
      respondsToSelector:@selector(application:didFailToRegisterForRemoteNotificationsWithError:)]);
}

/** In a SwiftUI `App` initializer, the application object itself doesn't exist yet. */
- (void)testProxyIsDeferredWhenThereIsNoApplication {
  gFakeApplication = nil;
  [GULAppDelegateSwizzler proxyOriginalDelegate];

  GULEmptyTestAppDelegate *realAppDelegate = [[GULEmptyTestAppDelegate alloc] init];
  gFakeApplication = [[GULFakeApplication alloc] init];
  gFakeApplication.delegate = realAppDelegate;

  [self postAppDidFinishLaunchingNotification];

  XCTAssertTrue([NSStringFromClass([realAppDelegate class]) hasPrefix:@"GUL_"]);
  // Only -proxyOriginalDelegateIncludingAPNSMethods adds the remote notification methods.
  XCTAssertFalse([realAppDelegate
      respondsToSelector:@selector(application:didRegisterForRemoteNotificationsWithDeviceToken:)]);
}

/** One SDK may request the remote notification methods and another may not. */
- (void)testDeferredProxyRequestsAreCombined {
  gFakeApplication.delegate = nil;
  [GULAppDelegateSwizzler proxyOriginalDelegateIncludingAPNSMethods];
  [GULAppDelegateSwizzler proxyOriginalDelegate];

  GULEmptyTestAppDelegate *realAppDelegate = [[GULEmptyTestAppDelegate alloc] init];
  gFakeApplication.delegate = realAppDelegate;

  [self postAppDidFinishLaunchingNotification];

  XCTAssertTrue([NSStringFromClass([realAppDelegate class]) hasPrefix:@"GUL_"]);
  XCTAssertTrue([realAppDelegate
      respondsToSelector:@selector(application:didRegisterForRemoteNotificationsWithDeviceToken:)]);
}

/** Once the app has launched without an App Delegate, proxying doesn't wait any longer. */
- (void)testProxyIsNotDeferredAfterAppDidFinishLaunching {
  gFakeApplication.delegate = nil;
  [GULAppDelegateSwizzler proxyOriginalDelegate];
  [self postAppDidFinishLaunchingNotification];

  // The deferred request ran without a delegate, so a later delegate isn't proxied.
  GULEmptyTestAppDelegate *realAppDelegate = [[GULEmptyTestAppDelegate alloc] init];
  gFakeApplication.delegate = realAppDelegate;
  [GULAppDelegateSwizzler proxyOriginalDelegate];
  [self postAppDidFinishLaunchingNotification];

  XCTAssertTrue([realAppDelegate isMemberOfClass:[GULEmptyTestAppDelegate class]]);
}

/** Apps that disable proxying keep the existing behavior. */
- (void)testProxyIsNotDeferredWhenProxyIsDisabled {
  gAppFakeInfoDictionary = @{kGULFirebaseAppDelegateProxyEnabledPlistKey : @NO};
  gFakeApplication.delegate = nil;
  [GULAppDelegateSwizzler proxyOriginalDelegate];

  GULEmptyTestAppDelegate *realAppDelegate = [[GULEmptyTestAppDelegate alloc] init];
  gFakeApplication.delegate = realAppDelegate;
  gAppFakeInfoDictionary = nil;
  [self postAppDidFinishLaunchingNotification];

  XCTAssertTrue([realAppDelegate isMemberOfClass:[GULEmptyTestAppDelegate class]]);
}
#endif  // !TARGET_OS_WATCH

#if SDK_HAS_USERACTIVITY
- (void)testHandleBackgroundSessionMethod {
  GULTestAppDelegate *realAppDelegate = [[GULTestAppDelegate alloc] init];
  [GULApplication sharedApplication].delegate = realAppDelegate;

  // Create the proxy.
  [GULAppDelegateSwizzler proxyOriginalDelegate];

  GULApplication *currentApplication = [GULApplication sharedApplication];
  NSString *sessionID = @"123";
  void (^nilHandler)(void) = nil;
  [realAppDelegate application:currentApplication
      handleEventsForBackgroundURLSession:sessionID
                        completionHandler:nilHandler];

  // Intentionally access the ivars directly. It should be set to the session ID as the real method
  // is called.
  XCTAssertEqualObjects(realAppDelegate->_backgroundSessionID, sessionID);
}
#endif  // SDK_HAS_USERACTIVITY

/** Tests registering and unregistering invalid interceptors. */
- (void)testInvalidInterceptor {
#pragma clang diagnostic push
#pragma clang diagnostic ignored "-Wnonnull"
  XCTAssertThrows([GULAppDelegateSwizzler registerAppDelegateInterceptor:nil],
                  @"Should not register nil interceptor");
#pragma clang diagnostic pop
  XCTAssertEqual([GULAppDelegateSwizzler interceptors].count, 0);

  // Try to register some random object that does not conform to application delegate.
  NSObject *randomObject = [[NSObject alloc] init];

  XCTAssertThrows([GULAppDelegateSwizzler
                      registerAppDelegateInterceptor:(id<GULApplicationDelegate>)randomObject],
                  @"Should not register interceptor that does not conform to %@Delegate",
                  kGULApplicationClassName);
  XCTAssertEqual([GULAppDelegateSwizzler interceptors].count, 0);

  GULTestInterceptorAppDelegate *interceptorAppDelegate =
      [[GULTestInterceptorAppDelegate alloc] init];
  GULAppDelegateInterceptorID interceptorID =
      [GULAppDelegateSwizzler registerAppDelegateInterceptor:interceptorAppDelegate];
  XCTAssertNotNil(interceptorID);
  XCTAssertEqual([GULAppDelegateSwizzler interceptors].count, 1);

  // Register the same object. Should not change the number of objects.
  XCTAssertNotNil([GULAppDelegateSwizzler registerAppDelegateInterceptor:interceptorAppDelegate]);
  XCTAssertEqual([GULAppDelegateSwizzler interceptors].count, 1);

  XCTAssertThrows([GULAppDelegateSwizzler unregisterAppDelegateInterceptorWithID:@""],
                  @"Should not unregister empty interceptor ID");
  XCTAssertEqual([GULAppDelegateSwizzler interceptors].count, 1);

  // Try to unregister an empty string. Should not remove anything.
#pragma clang diagnostic push
#pragma clang diagnostic ignored "-Wnonnull"
  XCTAssertThrows([GULAppDelegateSwizzler unregisterAppDelegateInterceptorWithID:nil],
                  @"Should not unregister nil interceptorID");
  XCTAssertEqual([GULAppDelegateSwizzler interceptors].count, 1);

  // Try to unregister a random string. Should not remove anything.
  [GULAppDelegateSwizzler unregisterAppDelegateInterceptorWithID:@"random ID"];
  XCTAssertEqual([GULAppDelegateSwizzler interceptors].count, 1);

  // Unregister the right one.
  [GULAppDelegateSwizzler unregisterAppDelegateInterceptorWithID:interceptorID];
  XCTAssertEqual([GULAppDelegateSwizzler interceptors].count, 0);
}

/** Tests that the description of appDelegate object doesn't change even after proxying it. */
- (void)testDescription {
  GULTestAppDelegate *realAppDelegate = [[GULTestAppDelegate alloc] init];
  [GULApplication sharedApplication].delegate = realAppDelegate;
  Class classBefore = [realAppDelegate class];
  NSString *descriptionBefore = [realAppDelegate description];

  [GULAppDelegateSwizzler proxyOriginalDelegate];

  Class classAfter = [realAppDelegate class];
  NSString *descriptionAfter = [realAppDelegate description];

  NSString *descriptionString =
      [NSString stringWithFormat:@"<GULTestAppDelegate: %p>", realAppDelegate];

  // The description must be the same even though the class has changed.
  XCTAssertEqualObjects(descriptionBefore, descriptionAfter);
  XCTAssertNotEqualObjects(classAfter, classBefore);
  XCTAssertEqualObjects(descriptionAfter, descriptionString);
}

/** Tests that methods that are not overridden by the App Delegate Proxy still work as expected. */
- (void)testNotOverriddenMethods {
  GULTestAppDelegate *realAppDelegate = [[GULTestAppDelegate alloc] init];
  [GULApplication sharedApplication].delegate = realAppDelegate;

  // Create the proxy.
  [GULAppDelegateSwizzler proxyOriginalDelegate];

  // Make sure that original class instance method still works.
  XCTAssertEqualObjects([realAppDelegate someArbitraryMethod], @"blabla");

  // Make sure that the new subclass inherits the original class method.
  XCTAssertEqual([[realAppDelegate class] someNumber], 890);

  // Make sure that the original class still works.
  XCTAssertEqual([GULTestAppDelegate someNumber], 890);
}

#if !SWIFT_PACKAGE
// TODO: Investigate why this test fails in Swift PM builds.

/** Tests that if the app delegate changes after it has been proxied, the App Delegate Swizzler
 *  handles it correctly.
 */
- (void)testAppDelegateInstance {
  // The test logic involves using KVC on the UIApplication.delegate property. This does not really
  // work well with OCMPartialMock([GULApplication sharedApplication]) and triggers issue
  // https://github.com/erikdoe/ocmock/issues/346.
  // Let's stop mocking the shared application for this particular test.

  GULTestAppDelegate *realAppDelegate = [[GULTestAppDelegate alloc] init];

  [GULApplication sharedApplication].delegate = realAppDelegate;
  [GULAppDelegateSwizzler proxyOriginalDelegate];

  XCTAssertEqualObjects([GULAppDelegateSwizzler originalDelegate], realAppDelegate);

  GULTestInterceptorAppDelegate *anotherAppDelegate = [[GULTestInterceptorAppDelegate alloc] init];
  XCTAssertNotEqualObjects(realAppDelegate, anotherAppDelegate);

  [GULApplication sharedApplication].delegate = anotherAppDelegate;
  // Make sure that the new delegate is swizzled out and set correctly.
  XCTAssertNil([GULAppDelegateSwizzler originalDelegate]);

  [GULAppDelegateSwizzler proxyOriginalDelegate];

  // Swizzling of an updated app delegate is not supported so far.
  XCTAssertNil([GULAppDelegateSwizzler originalDelegate]);
}
#endif

#pragma mark - Tests the behaviour with interceptors

#if TARGET_OS_IOS || TARGET_OS_TV
/** Tests that application:openURL:options: is invoked on the interceptor if it exists. */
- (void)testApplicationOpenURLOptionsIsInvokedOnInterceptors {
  GULFakeAppDelegateInterceptor *interceptor = [[GULFakeAppDelegateInterceptor alloc] init];
  GULFakeAppDelegateInterceptor *interceptor2 = [[GULFakeAppDelegateInterceptor alloc] init];

  NSURL *testURL = [[NSURL alloc] initWithString:@"https://www.google.com"];
  NSDictionary *testOpenURLOptions = @{UIApplicationOpenURLOptionUniversalLinksOnly : @"test"};

  GULTestAppDelegate *testAppDelegate = [[GULTestAppDelegate alloc] init];
  [GULApplication sharedApplication].delegate = testAppDelegate;

  [GULAppDelegateSwizzler proxyOriginalDelegate];
  [GULAppDelegateSwizzler registerAppDelegateInterceptor:interceptor];
  [GULAppDelegateSwizzler registerAppDelegateInterceptor:interceptor2];

  [testAppDelegate application:[GULApplication sharedApplication]
                       openURL:testURL
                       options:testOpenURLOptions];

  __block BOOL isCalled1 = NO;
  __block BOOL isCalled2 = NO;
  dispatch_sync(interceptor.syncQueue, ^{
    isCalled1 = interceptor.isApplicationOpenURLOptionsCalled;
  });
  dispatch_sync(interceptor2.syncQueue, ^{
    isCalled2 = interceptor2.isApplicationOpenURLOptionsCalled;
  });

  XCTAssertTrue(isCalled1);
  XCTAssertTrue(isCalled2);

  // Check that original implementation was called with proper parameters
  XCTAssertEqual(testAppDelegate.application, [GULApplication sharedApplication]);
  XCTAssertEqual(testAppDelegate.url, testURL);
}

/** Tests that the result of application:openURL:options: from all interceptors is ORed. */
- (void)testResultOfApplicationOpenURLOptionsIsORed {
  NSURL *testURL = [[NSURL alloc] initWithString:@"https://www.google.com"];
  NSDictionary *testOpenURLOptions = @{UIApplicationOpenURLOptionUniversalLinksOnly : @"test"};

  GULTestAppDelegate *testAppDelegate = [[GULTestAppDelegate alloc] init];
  [GULApplication sharedApplication].delegate = testAppDelegate;
  [GULAppDelegateSwizzler proxyOriginalDelegate];

  BOOL shouldOpen = [testAppDelegate application:[GULApplication sharedApplication]
                                         openURL:testURL
                                         options:testOpenURLOptions];
  // Verify that the original app delegate returns NO.
  XCTAssertFalse(shouldOpen);

  GULFakeAppDelegateInterceptor *interceptor = [[GULFakeAppDelegateInterceptor alloc] init];
  interceptor.shouldReturnYES = NO;
  [GULAppDelegateSwizzler registerAppDelegateInterceptor:interceptor];
  shouldOpen = [testAppDelegate application:[GULApplication sharedApplication]
                                    openURL:testURL
                                    options:testOpenURLOptions];
  // Verify that if the only interceptor returns NO, the value is still NO.
  XCTAssertFalse(shouldOpen);

  GULFakeAppDelegateInterceptor *interceptor2 = [[GULFakeAppDelegateInterceptor alloc] init];
  interceptor2.shouldReturnYES = YES;
  [GULAppDelegateSwizzler registerAppDelegateInterceptor:interceptor2];

  shouldOpen = [testAppDelegate application:[GULApplication sharedApplication]
                                    openURL:testURL
                                    options:testOpenURLOptions];
  // Verify that if one of the two interceptors returns YES, the value is YES.
  XCTAssertTrue(shouldOpen);
}
#endif  // TARGET_OS_IOS || TARGET_OS_TV

#if TARGET_OS_IOS || TARGET_OS_TV
/** Tests that application:handleEventsForBackgroundURLSession:completionHandler: is invoked on the
 *  interceptors if it exists.
 */
- (void)testApplicationHandleEventsForBackgroundURLSessionIsInvokedOnInterceptors {
  GULFakeAppDelegateInterceptor *interceptor = [[GULFakeAppDelegateInterceptor alloc] init];
  GULFakeAppDelegateInterceptor *interceptor2 = [[GULFakeAppDelegateInterceptor alloc] init];

  GULTestAppDelegate *testAppDelegate = [[GULTestAppDelegate alloc] init];
  [GULApplication sharedApplication].delegate = testAppDelegate;
  [GULAppDelegateSwizzler proxyOriginalDelegate];

  [GULAppDelegateSwizzler registerAppDelegateInterceptor:interceptor];
  [GULAppDelegateSwizzler registerAppDelegateInterceptor:interceptor2];

  NSString *backgroundSessionID = @"testBackgroundSessionID";
  [testAppDelegate application:[GULApplication sharedApplication]
      handleEventsForBackgroundURLSession:backgroundSessionID
                        completionHandler:^{
                        }];

  __block BOOL isCalled1 = NO;
  __block BOOL isCalled2 = NO;
  dispatch_sync(interceptor.syncQueue, ^{
    isCalled1 = interceptor.isApplicationHandleEventsForBackgroundURLSessionCalled;
  });
  dispatch_sync(interceptor2.syncQueue, ^{
    isCalled2 = interceptor2.isApplicationHandleEventsForBackgroundURLSessionCalled;
  });

  XCTAssertTrue(isCalled1);
  XCTAssertTrue(isCalled2);

  // Check that original implementation was called with proper parameters
  XCTAssertEqual(testAppDelegate.application, [GULApplication sharedApplication]);
  XCTAssertEqual(testAppDelegate->_backgroundSessionID, backgroundSessionID);
}
#endif  // TARGET_OS_IOS || TARGET_OS_TV

#if SDK_HAS_USERACTIVITY
/** Tests that application:continueUserActivity:restorationHandler: is invoked on the interceptors
 *  if it exists.
 */
- (void)testApplicationContinueUserActivityRestorationHandlerIsInvokedOnInterceptors {
  GULFakeAppDelegateInterceptor *interceptor = [[GULFakeAppDelegateInterceptor alloc] init];
  GULFakeAppDelegateInterceptor *interceptor2 = [[GULFakeAppDelegateInterceptor alloc] init];

  NSUserActivity *testUserActivity = [[NSUserActivity alloc] initWithActivityType:@"test"];

  GULTestAppDelegate *testAppDelegate = [[GULTestAppDelegate alloc] init];
  [GULApplication sharedApplication].delegate = testAppDelegate;
  [GULAppDelegateSwizzler proxyOriginalDelegate];

  [GULAppDelegateSwizzler registerAppDelegateInterceptor:interceptor];
  [GULAppDelegateSwizzler registerAppDelegateInterceptor:interceptor2];

  [testAppDelegate application:[GULApplication sharedApplication]
          continueUserActivity:testUserActivity
            restorationHandler:^(NSArray *restorableObjects){
            }];

  __block BOOL isCalled1 = NO;
  __block BOOL isCalled2 = NO;
  dispatch_sync(interceptor.syncQueue, ^{
    isCalled1 = interceptor.isApplicationContinueUserActivityCalled;
  });
  dispatch_sync(interceptor2.syncQueue, ^{
    isCalled2 = interceptor2.isApplicationContinueUserActivityCalled;
  });

  XCTAssertTrue(isCalled1);
  XCTAssertTrue(isCalled2);

  // Check that original implementation was called with proper parameters
  XCTAssertEqual(testAppDelegate.application, [GULApplication sharedApplication]);
  XCTAssertEqual(testAppDelegate.userActivity, testUserActivity);
}

/** Tests that the results of application:continueUserActivity:restorationHandler: from the
 *  interceptors are ORed.
 */
- (void)testApplicationContinueUserActivityRestorationHandlerResultsAreORed {
  GULTestAppDelegate *testAppDelegate = [[GULTestAppDelegate alloc] init];
  [GULApplication sharedApplication].delegate = testAppDelegate;
  [GULAppDelegateSwizzler proxyOriginalDelegate];
  NSUserActivity *testUserActivity = [[NSUserActivity alloc] initWithActivityType:@"test"];

  BOOL shouldContinueUserActivity = [testAppDelegate application:[GULApplication sharedApplication]
                                            continueUserActivity:testUserActivity
                                              restorationHandler:^(NSArray *restorableObjects){
                                              }];
  // Verify that it is NO when there are no interceptors.
  XCTAssertFalse(shouldContinueUserActivity);

  GULFakeAppDelegateInterceptor *interceptor = [[GULFakeAppDelegateInterceptor alloc] init];
  interceptor.shouldReturnYES = NO;
  [GULAppDelegateSwizzler registerAppDelegateInterceptor:interceptor];
  shouldContinueUserActivity = [testAppDelegate application:[GULApplication sharedApplication]
                                       continueUserActivity:testUserActivity
                                         restorationHandler:^(NSArray *restorableObjects){
                                         }];
  // Verify that it is NO when the only interceptor returns a NO.
  XCTAssertFalse(shouldContinueUserActivity);

  GULFakeAppDelegateInterceptor *interceptor2 = [[GULFakeAppDelegateInterceptor alloc] init];
  interceptor2.shouldReturnYES = YES;
  [GULAppDelegateSwizzler registerAppDelegateInterceptor:interceptor2];

  shouldContinueUserActivity = [testAppDelegate application:[GULApplication sharedApplication]
                                       continueUserActivity:testUserActivity
                                         restorationHandler:^(NSArray *restorableObjects){
                                         }];
  // Verify that if one of the two interceptors returns YES, the value is YES.
  XCTAssertTrue(shouldContinueUserActivity);
}
#endif  // SDK_HAS_USERACTIVITY

- (void)testApplicationDidRegisterForRemoteNotificationsIsInvokedOnInterceptors {
  NSData *deviceToken = [NSData data];
  GULApplication *application = [GULApplication sharedApplication];

  GULFakeAppDelegateInterceptor *interceptor = [[GULFakeAppDelegateInterceptor alloc] init];
  GULFakeAppDelegateInterceptor *interceptor2 = [[GULFakeAppDelegateInterceptor alloc] init];

  GULTestAppDelegate *testAppDelegate = [[GULTestAppDelegate alloc] init];
  [GULApplication sharedApplication].delegate = testAppDelegate;
  [GULAppDelegateSwizzler proxyOriginalDelegateIncludingAPNSMethods];

  [GULAppDelegateSwizzler registerAppDelegateInterceptor:interceptor];
  [GULAppDelegateSwizzler registerAppDelegateInterceptor:interceptor2];

  [testAppDelegate application:application
      didRegisterForRemoteNotificationsWithDeviceToken:deviceToken];

  __block BOOL isCalled1 = NO;
  __block BOOL isCalled2 = NO;
  dispatch_sync(interceptor.syncQueue, ^{
    isCalled1 = interceptor.isApplicationDidRegisterForRemoteNotificationsCalled;
  });
  dispatch_sync(interceptor2.syncQueue, ^{
    isCalled2 = interceptor2.isApplicationDidRegisterForRemoteNotificationsCalled;
  });

  XCTAssertTrue(isCalled1);
  XCTAssertTrue(isCalled2);

  XCTAssertEqual(testAppDelegate.application, application);
  XCTAssertEqual(testAppDelegate.remoteNotificationsDeviceToken, deviceToken);
}

- (void)testApplicationDidFailToRegisterForRemoteNotificationsIsInvokedOnInterceptors {
  NSError *error = [NSError errorWithDomain:@"test" code:-1 userInfo:nil];
  GULApplication *application = [GULApplication sharedApplication];

  GULFakeAppDelegateInterceptor *interceptor = [[GULFakeAppDelegateInterceptor alloc] init];
  GULFakeAppDelegateInterceptor *interceptor2 = [[GULFakeAppDelegateInterceptor alloc] init];

  GULTestAppDelegate *testAppDelegate = [[GULTestAppDelegate alloc] init];
  [GULApplication sharedApplication].delegate = testAppDelegate;
  [GULAppDelegateSwizzler proxyOriginalDelegateIncludingAPNSMethods];

  [GULAppDelegateSwizzler registerAppDelegateInterceptor:interceptor];
  [GULAppDelegateSwizzler registerAppDelegateInterceptor:interceptor2];

  [testAppDelegate application:application didFailToRegisterForRemoteNotificationsWithError:error];

  __block BOOL isCalled1 = NO;
  __block BOOL isCalled2 = NO;
  dispatch_sync(interceptor.syncQueue, ^{
    isCalled1 = interceptor.isApplicationDidFailToRegisterForRemoteNotificationsCalled;
  });
  dispatch_sync(interceptor2.syncQueue, ^{
    isCalled2 = interceptor2.isApplicationDidFailToRegisterForRemoteNotificationsCalled;
  });

  XCTAssertTrue(isCalled1);
  XCTAssertTrue(isCalled2);

  XCTAssertEqual(testAppDelegate.application, application);
  XCTAssertEqual(testAppDelegate.failToRegisterForRemoteNotificationsError, error);
}

#if (TARGET_OS_IOS || TARGET_OS_TV) && !TARGET_OS_MACCATALYST
- (void)testApplicationDidReceiveRemoteNotificationWithCompletionIsInvokedOnInterceptors {
  NSDictionary *notification = @{};
  GULApplication *application = [GULApplication sharedApplication];
  void (^completion)(UIBackgroundFetchResult) = ^(UIBackgroundFetchResult result) {
  };

  GULFakeAppDelegateInterceptor *interceptor = [[GULFakeAppDelegateInterceptor alloc] init];
  GULFakeAppDelegateInterceptor *interceptor2 = [[GULFakeAppDelegateInterceptor alloc] init];

  GULTestAppDelegate *testAppDelegate = [[GULTestAppDelegate alloc] init];
  [GULApplication sharedApplication].delegate = testAppDelegate;
  [GULAppDelegateSwizzler proxyOriginalDelegateIncludingAPNSMethods];

  [GULAppDelegateSwizzler registerAppDelegateInterceptor:interceptor];
  [GULAppDelegateSwizzler registerAppDelegateInterceptor:interceptor2];

  [testAppDelegate application:application
      didReceiveRemoteNotification:notification
            fetchCompletionHandler:completion];

  __block BOOL isCalled1 = NO;
  __block BOOL isCalled2 = NO;
  dispatch_sync(interceptor.syncQueue, ^{
    isCalled1 = interceptor.isApplicationDidReceiveRemoteNotificationWithCompletionCalled;
  });
  dispatch_sync(interceptor2.syncQueue, ^{
    isCalled2 = interceptor2.isApplicationDidReceiveRemoteNotificationWithCompletionCalled;
  });

  XCTAssertTrue(isCalled1);
  XCTAssertTrue(isCalled2);

  XCTAssertEqual(testAppDelegate.application, application);
  XCTAssertEqual(testAppDelegate.remoteNotification, notification);
}

- (void)verifyCompletionCalledForObserverResult:(UIBackgroundFetchResult)observerResult1
                          anotherObserverResult:(UIBackgroundFetchResult)observerResult2
                                 swizzledResult:(UIBackgroundFetchResult)swizzledResult
                                 expectedResult:(UIBackgroundFetchResult)expectedResult {
  NSDictionary *notification = @{};
  GULApplication *application = [GULApplication sharedApplication];

  XCTestExpectation *completionExpectation =
      [[XCTestExpectation alloc] initWithDescription:@"Completion called once"];

  void (^completion)(UIBackgroundFetchResult) = ^(UIBackgroundFetchResult result) {
    XCTAssertEqual(result, expectedResult);
    [completionExpectation fulfill];
  };

  GULFakeAppDelegateInterceptor *interceptor = [[GULFakeAppDelegateInterceptor alloc] init];
  interceptor.onDidReceiveRemoteNotificationWithCompletion =
      ^(NSDictionary *userInfo, void (^completionHandler)(UIBackgroundFetchResult)) {
        completionHandler(observerResult1);
      };

  GULFakeAppDelegateInterceptor *interceptor2 = [[GULFakeAppDelegateInterceptor alloc] init];
  interceptor2.onDidReceiveRemoteNotificationWithCompletion =
      ^(NSDictionary *userInfo, void (^completionHandler)(UIBackgroundFetchResult)) {
        completionHandler(observerResult2);
      };

  GULTestAppDelegate *testAppDelegate = [[GULTestAppDelegate alloc] init];
  [GULApplication sharedApplication].delegate = testAppDelegate;
  [GULAppDelegateSwizzler proxyOriginalDelegateIncludingAPNSMethods];

  [GULAppDelegateSwizzler registerAppDelegateInterceptor:interceptor];
  [GULAppDelegateSwizzler registerAppDelegateInterceptor:interceptor2];

  [testAppDelegate application:application
      didReceiveRemoteNotification:notification
            fetchCompletionHandler:completion];
  testAppDelegate.remoteNotificationCompletionHandler(swizzledResult);
  [self waitForExpectations:@[ completionExpectation ] timeout:0.1];
}

- (void)testApplicationDidReceiveRemoteNotificationWithCompletionCompletionIsCalledOnce {
  [self verifyCompletionCalledForObserverResult:UIBackgroundFetchResultNoData
                          anotherObserverResult:UIBackgroundFetchResultNoData
                                 swizzledResult:UIBackgroundFetchResultNoData
                                 expectedResult:UIBackgroundFetchResultNoData];
}

- (void)
    testApplicationDidReceiveRemoteNotificationWithCompletionCompletionIsCalledOnce_HandleFailedState {
  [self verifyCompletionCalledForObserverResult:UIBackgroundFetchResultFailed
                          anotherObserverResult:UIBackgroundFetchResultFailed
                                 swizzledResult:UIBackgroundFetchResultFailed
                                 expectedResult:UIBackgroundFetchResultFailed];
}

- (void)testApplicationDidReceiveRemoteNotificationWithCompletionCompletionIsCalledOnce_NoData {
  [self verifyCompletionCalledForObserverResult:UIBackgroundFetchResultNoData
                          anotherObserverResult:UIBackgroundFetchResultFailed
                                 swizzledResult:UIBackgroundFetchResultFailed
                                 expectedResult:UIBackgroundFetchResultNoData];
}
- (void)
    testApplicationDidReceiveRemoteNotificationWithCompletionCompletionIsCalledOnce_HandleNewDataState_OthersFailed {
  [self verifyCompletionCalledForObserverResult:UIBackgroundFetchResultNewData
                          anotherObserverResult:UIBackgroundFetchResultFailed
                                 swizzledResult:UIBackgroundFetchResultFailed
                                 expectedResult:UIBackgroundFetchResultNewData];
}

- (void)
    testApplicationDidReceiveRemoteNotificationWithCompletionCompletionIsCalledOnce_HandleNewDataState_OthersNoData {
  [self verifyCompletionCalledForObserverResult:UIBackgroundFetchResultNewData
                          anotherObserverResult:UIBackgroundFetchResultNoData
                                 swizzledResult:UIBackgroundFetchResultNoData
                                 expectedResult:UIBackgroundFetchResultNewData];
}

- (void)
    testApplicationDidReceiveRemoteNotificationWithCompletionCompletionIsCalledOnce_HandleNewDataState_OthersNoDataFailed {
  [self verifyCompletionCalledForObserverResult:UIBackgroundFetchResultNewData
                          anotherObserverResult:UIBackgroundFetchResultNoData
                                 swizzledResult:UIBackgroundFetchResultFailed
                                 expectedResult:UIBackgroundFetchResultNewData];
}

- (void)testApplicationDidReceiveRemoteNotificationWithCompletionImplementationIsAdded {
  // The delegate must have an application:didReceiveRemoteNotification:fetchCompletionHandler:
  // implementation
  GULTestInterceptorAppDelegate *delegate = [[GULTestInterceptorAppDelegate alloc] init];
  [GULApplication sharedApplication].delegate = delegate;

  XCTAssertFalse([delegate
      respondsToSelector:@selector(
                             application:didReceiveRemoteNotification:fetchCompletionHandler:)]);

  [GULAppDelegateSwizzler proxyOriginalDelegateIncludingAPNSMethods];

  XCTAssertTrue([delegate
      respondsToSelector:@selector(
                             application:didReceiveRemoteNotification:fetchCompletionHandler:)]);
}
#endif  // TARGET_OS_IOS || TARGET_OS_TV

#pragma mark - Tests to test that Plist flag is honored

/** Tests that app delegate proxy is enabled when there is no Info.plist dictionary. */
- (void)testAppProxyPlistFlag_NoFlag {
  gAppFakeInfoDictionary = nil;
  XCTAssertTrue([GULAppDelegateSwizzler isAppDelegateProxyEnabled]);
}

- (void)testAppProxyPlistFlag_NoAppDelegateProxyKey {
  gAppFakeInfoDictionary = @{@"randomKey" : @"randomValue"};
  XCTAssertTrue([GULAppDelegateSwizzler isAppDelegateProxyEnabled]);
}

- (void)testAppProxyPlistFlag_FirebaseEnabled {
  gAppFakeInfoDictionary = @{kGULFirebaseAppDelegateProxyEnabledPlistKey : @(YES)};
  XCTAssertTrue([GULAppDelegateSwizzler isAppDelegateProxyEnabled]);
}

- (void)testAppProxyPlistFlag_GoogleEnabled {
  gAppFakeInfoDictionary = @{kGULGoogleAppDelegateProxyEnabledPlistKey : @(YES)};
  XCTAssertTrue([GULAppDelegateSwizzler isAppDelegateProxyEnabled]);
}

- (void)testAppProxyPlist_WrongFirebaseDisableFlagValueType {
  gAppFakeInfoDictionary = @{kGULFirebaseAppDelegateProxyEnabledPlistKey : @"NO"};
  XCTAssertTrue([GULAppDelegateSwizzler isAppDelegateProxyEnabled]);
}

- (void)testAppProxyPlist_WrongGoogleDisableFlagValueType {
  gAppFakeInfoDictionary = @{kGULGoogleAppDelegateProxyEnabledPlistKey : @"NO"};
  XCTAssertTrue([GULAppDelegateSwizzler isAppDelegateProxyEnabled]);
}

- (void)testAppProxyPlist_FirebaseDisableFlag {
  gAppFakeInfoDictionary = @{kGULFirebaseAppDelegateProxyEnabledPlistKey : @(NO)};
  NSLog(@"gAppFakeInfoDictionary: %@", gAppFakeInfoDictionary);
  NSLog(@"mainBundle: %@", [NSBundle mainBundle]);
  NSLog(@"infoDictionary: %@", [NSBundle mainBundle].infoDictionary);
  XCTAssertFalse([GULAppDelegateSwizzler isAppDelegateProxyEnabled]);
}

- (void)testAppProxyPlist_GoogleDisableFlag {
  gAppFakeInfoDictionary = @{kGULGoogleAppDelegateProxyEnabledPlistKey : @(NO)};
  XCTAssertFalse([GULAppDelegateSwizzler isAppDelegateProxyEnabled]);
}

- (void)testAppProxyPlist_GoogleDisableFlagFirebaseEnableFlag {
  gAppFakeInfoDictionary = @{
    kGULGoogleAppDelegateProxyEnabledPlistKey : @(NO),
    kGULFirebaseAppDelegateProxyEnabledPlistKey : @(YES)
  };
  XCTAssertFalse([GULAppDelegateSwizzler isAppDelegateProxyEnabled]);
}

- (void)testAppProxyPlist_FirebaseDisableFlagGoogleEnableFlag {
  gAppFakeInfoDictionary = @{
    kGULGoogleAppDelegateProxyEnabledPlistKey : @(YES),
    kGULFirebaseAppDelegateProxyEnabledPlistKey : @(NO)
  };
  XCTAssertFalse([GULAppDelegateSwizzler isAppDelegateProxyEnabled]);
}

- (void)testAppProxyPlist_FirebaseDisableFlagGoogleDisableFlag {
  gAppFakeInfoDictionary = @{
    kGULGoogleAppDelegateProxyEnabledPlistKey : @(NO),
    kGULFirebaseAppDelegateProxyEnabledPlistKey : @(NO)
  };
  XCTAssertFalse([GULAppDelegateSwizzler isAppDelegateProxyEnabled]);
}

- (void)testAppDelegateIsNotProxiedWhenDisabled {
  gAppFakeInfoDictionary = @{kGULFirebaseAppDelegateProxyEnabledPlistKey : @(NO)};
  XCTAssertFalse([GULAppDelegateSwizzler isAppDelegateProxyEnabled]);

  id originalAppDelegate = [[GULTestAppDelegate alloc] init];
  Class originalAppDelegateClass = [originalAppDelegate class];
  XCTAssertNotNil(originalAppDelegate);
  [GULApplication sharedApplication].delegate = originalAppDelegate;

  [GULAppDelegateSwizzler proxyOriginalDelegate];
  [GULAppDelegateSwizzler proxyOriginalDelegateIncludingAPNSMethods];
  XCTAssertEqualObjects([originalAppDelegate class], originalAppDelegateClass);
}

- (void)testAppDelegateIsProxiedWhenEnabled {
  XCTAssertTrue([GULAppDelegateSwizzler isAppDelegateProxyEnabled]);

  id originalAppDelegate = [[GULTestAppDelegate alloc] init];
  Class originalAppDelegateClass = [originalAppDelegate class];
  XCTAssertNotNil(originalAppDelegate);
  [GULApplication sharedApplication].delegate = originalAppDelegate;

  [GULAppDelegateSwizzler proxyOriginalDelegate];
  XCTAssertNotEqualObjects([originalAppDelegate class], originalAppDelegateClass);
}

- (void)testAppDelegateIsProxiedIncludingAPNSMethodsWhenEnabled {
  XCTAssertTrue([GULAppDelegateSwizzler isAppDelegateProxyEnabled]);

  id originalAppDelegate = [[GULTestAppDelegate alloc] init];
  Class originalAppDelegateClass = [originalAppDelegate class];
  XCTAssertNotNil(originalAppDelegate);
  [GULApplication sharedApplication].delegate = originalAppDelegate;

  [GULAppDelegateSwizzler proxyOriginalDelegateIncludingAPNSMethods];
  XCTAssertNotEqualObjects([originalAppDelegate class], originalAppDelegateClass);
}

#pragma mark - Fast forwarding App Delegates

/** Tests that an App Delegate which forwards the remote notification selectors, rather than
 *  implementing them, still receives them after proxying.
 */
- (void)testForwardingAppDelegateReceivesRemoteNotificationsCallbacks {
  GULApplication *application = [GULApplication sharedApplication];
  GULForwardingTestAppDelegate *forwardingDelegate = [[GULForwardingTestAppDelegate alloc] init];
  GULTestAppDelegate *realDelegate = (GULTestAppDelegate *)forwardingDelegate.forwardingTarget;

  [GULApplication sharedApplication].delegate = forwardingDelegate;
  [GULAppDelegateSwizzler proxyOriginalDelegateIncludingAPNSMethods];

  id<GULApplicationDelegate> proxiedDelegate = (id<GULApplicationDelegate>)forwardingDelegate;

  NSData *deviceToken = [NSData data];
  [proxiedDelegate application:application
      didRegisterForRemoteNotificationsWithDeviceToken:deviceToken];
  XCTAssertEqual(realDelegate.remoteNotificationsDeviceToken, deviceToken);

  NSError *error = [NSError errorWithDomain:@"test" code:-1 userInfo:nil];
  [proxiedDelegate application:application didFailToRegisterForRemoteNotificationsWithError:error];
  XCTAssertEqual(realDelegate.failToRegisterForRemoteNotificationsError, error);
}

/** Same, for the user activity callback, which is proxied without the APNS methods. */
- (void)testForwardingAppDelegateReceivesContinueUserActivity {
  GULApplication *application = [GULApplication sharedApplication];
  GULForwardingTestAppDelegate *forwardingDelegate = [[GULForwardingTestAppDelegate alloc] init];
  GULTestAppDelegate *realDelegate = (GULTestAppDelegate *)forwardingDelegate.forwardingTarget;

  [GULApplication sharedApplication].delegate = forwardingDelegate;
  [GULAppDelegateSwizzler proxyOriginalDelegate];

  NSUserActivity *userActivity = [[NSUserActivity alloc] initWithActivityType:@"test"];
  id<GULApplicationDelegate> proxiedDelegate = (id<GULApplicationDelegate>)forwardingDelegate;
  [proxiedDelegate application:application
          continueUserActivity:userActivity
            restorationHandler:^(NSArray *restorableObjects){
            }];

  XCTAssertEqual(realDelegate.userActivity, userActivity);
}

/** Interceptors must keep working for a forwarding App Delegate. */
- (void)testForwardingAppDelegateStillNotifiesInterceptors {
  GULApplication *application = [GULApplication sharedApplication];
  GULForwardingTestAppDelegate *forwardingDelegate = [[GULForwardingTestAppDelegate alloc] init];
  GULFakeAppDelegateInterceptor *interceptor = [[GULFakeAppDelegateInterceptor alloc] init];

  [GULApplication sharedApplication].delegate = forwardingDelegate;
  [GULAppDelegateSwizzler proxyOriginalDelegateIncludingAPNSMethods];
  [GULAppDelegateSwizzler registerAppDelegateInterceptor:interceptor];

  id<GULApplicationDelegate> proxiedDelegate = (id<GULApplicationDelegate>)forwardingDelegate;
  [proxiedDelegate application:application
      didRegisterForRemoteNotificationsWithDeviceToken:[NSData data]];

  __block BOOL isCalled = NO;
  dispatch_sync(interceptor.syncQueue, ^{
    isCalled = interceptor.isApplicationDidRegisterForRemoteNotificationsCalled;
  });
  XCTAssertTrue(isCalled);
  XCTAssertNotNil(
      ((GULTestAppDelegate *)forwardingDelegate.forwardingTarget).remoteNotificationsDeviceToken);
}

/** Tests that the value returned by the forwarded selector is propagated back to the caller. */
- (void)testForwardingAppDelegatePropagatesReturnValue {
  GULApplication *application = [GULApplication sharedApplication];
#if TARGET_OS_IOS || TARGET_OS_TV
  NSURL *url = [NSURL URLWithString:@"https://example.com"];
#endif  // TARGET_OS_IOS || TARGET_OS_TV
  NSUserActivity *userActivity = [[NSUserActivity alloc] initWithActivityType:@"test"];

  GULForwardingTestAppDelegate *returningDelegate = [[GULForwardingTestAppDelegate alloc]
      initWithForwardingTarget:[[GULReturningTestAppDelegate alloc] init]];
  [GULApplication sharedApplication].delegate = returningDelegate;
  [GULAppDelegateSwizzler proxyOriginalDelegate];

  id<GULApplicationDelegate> proxiedReturningDelegate =
      (id<GULApplicationDelegate>)returningDelegate;
#if TARGET_OS_IOS || TARGET_OS_TV
  XCTAssertTrue([proxiedReturningDelegate application:application openURL:url options:@{}]);
#endif  // TARGET_OS_IOS || TARGET_OS_TV
  XCTAssertTrue([proxiedReturningDelegate application:application
                                 continueUserActivity:userActivity
                                   restorationHandler:^(NSArray *restorableObjects){
                                   }]);

  [GULAppDelegateSwizzler resetProxyOriginalDelegateOnceToken];

  // GULTestAppDelegate returns NO from both, which must be propagated just the same.
  GULForwardingTestAppDelegate *forwardingDelegate = [[GULForwardingTestAppDelegate alloc] init];
  [GULApplication sharedApplication].delegate = forwardingDelegate;
  [GULAppDelegateSwizzler proxyOriginalDelegate];

  id<GULApplicationDelegate> proxiedDelegate = (id<GULApplicationDelegate>)forwardingDelegate;
#if TARGET_OS_IOS || TARGET_OS_TV
  XCTAssertFalse([proxiedDelegate application:application openURL:url options:@{}]);
#endif  // TARGET_OS_IOS || TARGET_OS_TV
  XCTAssertFalse([proxiedDelegate application:application
                         continueUserActivity:userActivity
                           restorationHandler:^(NSArray *restorableObjects){
                           }]);
}

#if TARGET_OS_IOS || TARGET_OS_TV
/** Tests that the completion handler of a forwarded selector reaches the delegate unchanged. */
- (void)testForwardingAppDelegateForwardsCompletionHandlers {
  GULApplication *application = [GULApplication sharedApplication];
  GULForwardingTestAppDelegate *forwardingDelegate = [[GULForwardingTestAppDelegate alloc] init];
  GULTestAppDelegate *realDelegate = (GULTestAppDelegate *)forwardingDelegate.forwardingTarget;

  [GULApplication sharedApplication].delegate = forwardingDelegate;
  [GULAppDelegateSwizzler proxyOriginalDelegateIncludingAPNSMethods];

  id<GULApplicationDelegate> proxiedDelegate = (id<GULApplicationDelegate>)forwardingDelegate;

  XCTestExpectation *backgroundSessionCalled =
      [self expectationWithDescription:@"background session completion handler"];
  [proxiedDelegate application:application
      handleEventsForBackgroundURLSession:@"session"
                        completionHandler:^{
                          [backgroundSessionCalled fulfill];
                        }];
  XCTAssertNotNil(realDelegate.backgroundSessionCompletionHandler);
  if (realDelegate.backgroundSessionCompletionHandler) {
    realDelegate.backgroundSessionCompletionHandler();
  }

  XCTestExpectation *remoteNotificationCalled =
      [self expectationWithDescription:@"remote notification completion handler"];
  [proxiedDelegate application:application
      didReceiveRemoteNotification:@{@"test" : @"test"}
            fetchCompletionHandler:^(UIBackgroundFetchResult result) {
              XCTAssertEqual(result, UIBackgroundFetchResultNewData);
              [remoteNotificationCalled fulfill];
            }];
  XCTAssertNotNil(realDelegate.remoteNotificationCompletionHandler);
  if (realDelegate.remoteNotificationCompletionHandler) {
    realDelegate.remoteNotificationCompletionHandler(UIBackgroundFetchResultNewData);
  }

  [self waitForExpectations:@[ backgroundSessionCalled, remoteNotificationCalled ] timeout:1];
}
#endif  // TARGET_OS_IOS || TARGET_OS_TV

#if (TARGET_OS_IOS || TARGET_OS_TV) && !TARGET_OS_MACCATALYST
/** Tests that the fetch results of interceptors and a forwarding App Delegate are merged into a
 *  single call of the original completion handler.
 */
- (void)testForwardingAppDelegateMergesFetchResultWithInterceptors {
  GULApplication *application = [GULApplication sharedApplication];
  GULForwardingTestAppDelegate *forwardingDelegate = [[GULForwardingTestAppDelegate alloc] init];
  GULTestAppDelegate *realDelegate = (GULTestAppDelegate *)forwardingDelegate.forwardingTarget;

  GULFakeAppDelegateInterceptor *interceptor = [[GULFakeAppDelegateInterceptor alloc] init];
  interceptor.onDidReceiveRemoteNotificationWithCompletion =
      ^(NSDictionary *userInfo, void (^completionHandler)(UIBackgroundFetchResult)) {
        completionHandler(UIBackgroundFetchResultNoData);
      };

  [GULApplication sharedApplication].delegate = forwardingDelegate;
  [GULAppDelegateSwizzler proxyOriginalDelegateIncludingAPNSMethods];
  [GULAppDelegateSwizzler registerAppDelegateInterceptor:interceptor];

  XCTestExpectation *completionCalled = [self expectationWithDescription:@"Completion called once"];
  completionCalled.assertForOverFulfill = YES;

  id<GULApplicationDelegate> proxiedDelegate = (id<GULApplicationDelegate>)forwardingDelegate;
  [proxiedDelegate application:application
      didReceiveRemoteNotification:@{@"test" : @"test"}
            fetchCompletionHandler:^(UIBackgroundFetchResult result) {
              XCTAssertEqual(result, UIBackgroundFetchResultNewData);
              [completionCalled fulfill];
            }];

  XCTAssertNotNil(realDelegate.remoteNotificationCompletionHandler);
  if (realDelegate.remoteNotificationCompletionHandler) {
    realDelegate.remoteNotificationCompletionHandler(UIBackgroundFetchResultNewData);
  }

  [self waitForExpectations:@[ completionCalled ] timeout:1];
}
#endif  // (TARGET_OS_IOS || TARGET_OS_TV) && !TARGET_OS_MACCATALYST

/** Tests that a forwarding App Delegate whose target does not implement a selector falls through
 *  safely rather than raising.
 */
- (void)testForwardingAppDelegateWithoutImplementationDoesNotRaise {
  GULApplication *application = [GULApplication sharedApplication];
  GULForwardingTestAppDelegate *forwardingDelegate = [[GULForwardingTestAppDelegate alloc]
      initWithForwardingTarget:[[GULEmptyTestAppDelegate alloc] init]];

  [GULApplication sharedApplication].delegate = forwardingDelegate;
  [GULAppDelegateSwizzler proxyOriginalDelegateIncludingAPNSMethods];

  id<GULApplicationDelegate> proxiedDelegate = (id<GULApplicationDelegate>)forwardingDelegate;

  XCTAssertNoThrow([proxiedDelegate application:application
      didRegisterForRemoteNotificationsWithDeviceToken:[NSData data]]);
  XCTAssertNoThrow([proxiedDelegate application:application
      didFailToRegisterForRemoteNotificationsWithError:[NSError errorWithDomain:@"test"
                                                                           code:-1
                                                                       userInfo:nil]]);
#if TARGET_OS_IOS || TARGET_OS_TV
  XCTAssertNoThrow([proxiedDelegate application:application
                   didReceiveRemoteNotification:@{}
                         fetchCompletionHandler:^(UIBackgroundFetchResult result){
                         }]);
#endif  // TARGET_OS_IOS || TARGET_OS_TV

  __block BOOL continueUserActivityResult = YES;
  XCTAssertNoThrow(continueUserActivityResult = [proxiedDelegate
                                application:application
                       continueUserActivity:[[NSUserActivity alloc] initWithActivityType:@"t"]
                         restorationHandler:^(NSArray *restorableObjects){
                         }]);
  XCTAssertFalse(continueUserActivityResult);
}

#pragma mark - App Delegates that override respondsToSelector:

/** The system checks -respondsToSelector: before it sends an optional App Delegate callback. The
 *  App Delegate SwiftUI installs overrides -respondsToSelector: and doesn't report the methods the
 *  proxy adds, so without the proxy's own -respondsToSelector:, interceptors would never receive
 *  callbacks the app's delegate doesn't implement.
 */
- (void)testProxyReportsItsMethodsWhenAppDelegateOverridesRespondsToSelector {
  GULApplication *application = [GULApplication sharedApplication];
  GULSelectiveRespondsTestAppDelegate *appDelegate = [[GULSelectiveRespondsTestAppDelegate alloc]
      initWithForwardingTarget:[[GULEmptyTestAppDelegate alloc] init]];
  GULFakeAppDelegateInterceptor *interceptor = [[GULFakeAppDelegateInterceptor alloc] init];
  SEL didRegisterSEL = @selector(application:didRegisterForRemoteNotificationsWithDeviceToken:);
  SEL didFailSEL = @selector(application:didFailToRegisterForRemoteNotificationsWithError:);
  XCTAssertFalse([appDelegate respondsToSelector:didRegisterSEL]);

  [GULApplication sharedApplication].delegate = appDelegate;
  [GULAppDelegateSwizzler proxyOriginalDelegateIncludingAPNSMethods];
  [GULAppDelegateSwizzler registerAppDelegateInterceptor:interceptor];

  XCTAssertTrue([appDelegate respondsToSelector:didRegisterSEL]);
  XCTAssertTrue([appDelegate respondsToSelector:didFailSEL]);
#if TARGET_OS_IOS || TARGET_OS_TV
  // application:openURL:options: is only added when the original App Delegate already responds to
  // it, so it must stay NO here.
  XCTAssertFalse([appDelegate respondsToSelector:@selector(application:openURL:options:)]);
#endif  // TARGET_OS_IOS || TARGET_OS_TV
  // The App Delegate still answers for the selectors the proxy doesn't add.
  XCTAssertTrue([appDelegate respondsToSelector:@selector(forwardingTarget)]);
  XCTAssertFalse([appDelegate respondsToSelector:@selector(someArbitraryMethod)]);

  // Send the callback the way the system does.
  id<GULApplicationDelegate> proxiedDelegate = (id<GULApplicationDelegate>)appDelegate;
  if ([proxiedDelegate respondsToSelector:didRegisterSEL]) {
    [proxiedDelegate application:application
        didRegisterForRemoteNotificationsWithDeviceToken:[NSData data]];
  }
  __block BOOL isCalled = NO;
  dispatch_sync(interceptor.syncQueue, ^{
    isCalled = interceptor.isApplicationDidRegisterForRemoteNotificationsCalled;
  });
  XCTAssertTrue(isCalled);
}

/** When the app's delegate implements a callback, both it and the interceptors receive it. */
- (void)testSelectiveRespondsAppDelegateStillReceivesForwardedCallbacks {
  GULApplication *application = [GULApplication sharedApplication];
  GULSelectiveRespondsTestAppDelegate *appDelegate =
      [[GULSelectiveRespondsTestAppDelegate alloc] init];
  GULTestAppDelegate *realDelegate = (GULTestAppDelegate *)appDelegate.forwardingTarget;
  GULFakeAppDelegateInterceptor *interceptor = [[GULFakeAppDelegateInterceptor alloc] init];
  SEL didRegisterSEL = @selector(application:didRegisterForRemoteNotificationsWithDeviceToken:);

  [GULApplication sharedApplication].delegate = appDelegate;
  [GULAppDelegateSwizzler proxyOriginalDelegateIncludingAPNSMethods];
  [GULAppDelegateSwizzler registerAppDelegateInterceptor:interceptor];

  NSData *deviceToken = [NSData data];
  id<GULApplicationDelegate> proxiedDelegate = (id<GULApplicationDelegate>)appDelegate;
  XCTAssertTrue([proxiedDelegate respondsToSelector:didRegisterSEL]);
  [proxiedDelegate application:application
      didRegisterForRemoteNotificationsWithDeviceToken:deviceToken];

  XCTAssertEqual(realDelegate.remoteNotificationsDeviceToken, deviceToken);
  __block BOOL isCalled = NO;
  dispatch_sync(interceptor.syncQueue, ^{
    isCalled = interceptor.isApplicationDidRegisterForRemoteNotificationsCalled;
  });
  XCTAssertTrue(isCalled);
}

/** A method the App Delegate implements but doesn't report stays unreported. Reporting it would
 *  make the system call the App Delegate's implementation through the proxy.
 */
- (void)testProxyKeepsNoForMethodsTheAppDelegateImplements {
  GULHidingTestAppDelegate *appDelegate = [[GULHidingTestAppDelegate alloc] init];
  SEL didRegisterSEL = @selector(application:didRegisterForRemoteNotificationsWithDeviceToken:);
  SEL didFailSEL = @selector(application:didFailToRegisterForRemoteNotificationsWithError:);
  XCTAssertFalse([appDelegate respondsToSelector:didRegisterSEL]);

  [GULApplication sharedApplication].delegate = appDelegate;
  [GULAppDelegateSwizzler proxyOriginalDelegateIncludingAPNSMethods];

  XCTAssertTrue([NSStringFromClass([appDelegate class]) hasPrefix:@"GUL_"]);
  XCTAssertFalse([appDelegate respondsToSelector:didRegisterSEL]);
  XCTAssertTrue([appDelegate respondsToSelector:didFailSEL]);
}

/** Proxying in two steps should report only the methods added at each step. */
- (void)testTwoStepProxyingUpdatesRespondsToSelector {
  GULSelectiveRespondsTestAppDelegate *appDelegate = [[GULSelectiveRespondsTestAppDelegate alloc]
      initWithForwardingTarget:[[GULEmptyTestAppDelegate alloc] init]];
  SEL continueActivitySEL = @selector(application:continueUserActivity:restorationHandler:);
  SEL didRegisterSEL = @selector(application:didRegisterForRemoteNotificationsWithDeviceToken:);
  SEL didFailSEL = @selector(application:didFailToRegisterForRemoteNotificationsWithError:);

  [GULApplication sharedApplication].delegate = appDelegate;
  [GULAppDelegateSwizzler proxyOriginalDelegate];

  XCTAssertTrue([appDelegate respondsToSelector:continueActivitySEL]);
  XCTAssertFalse([appDelegate respondsToSelector:didRegisterSEL]);
  XCTAssertFalse([appDelegate respondsToSelector:didFailSEL]);
#if TARGET_OS_IOS || TARGET_OS_TV
  SEL didReceiveSEL = @selector(application:didReceiveRemoteNotification:fetchCompletionHandler:);
  XCTAssertFalse([appDelegate respondsToSelector:didReceiveSEL]);
  XCTAssertFalse([appDelegate respondsToSelector:@selector(application:openURL:options:)]);
#endif  // TARGET_OS_IOS || TARGET_OS_TV

  [GULAppDelegateSwizzler proxyOriginalDelegateIncludingAPNSMethods];

  XCTAssertTrue([appDelegate respondsToSelector:didRegisterSEL]);
  XCTAssertTrue([appDelegate respondsToSelector:didFailSEL]);
#if TARGET_OS_IOS || TARGET_OS_TV
  XCTAssertTrue([appDelegate respondsToSelector:didReceiveSEL]);
  XCTAssertFalse([appDelegate respondsToSelector:@selector(application:openURL:options:)]);
#endif  // TARGET_OS_IOS || TARGET_OS_TV
}

/** An App Delegate like FlutterAppDelegate may return a forwarding target even when its own
 *  -respondsToSelector: returns NO. When the proxy reports YES so interceptors can run, it must not
 *  forward to that target (otherwise, for completion-handler callbacks, the target may never invoke
 *  the completion handler).
 */
- (void)testProxyDoesNotForwardWhenRealClassRespondsNo {
  GULApplication *application = [GULApplication sharedApplication];
  GULUnconditionalForwardingTestAppDelegate *appDelegate =
      [[GULUnconditionalForwardingTestAppDelegate alloc] init];
  appDelegate.reportsSelector = NO;

  GULFakeAppDelegateInterceptor *interceptor = [[GULFakeAppDelegateInterceptor alloc] init];
#if (TARGET_OS_IOS || TARGET_OS_TV) && !TARGET_OS_MACCATALYST
  interceptor.onDidReceiveRemoteNotificationWithCompletion =
      ^(NSDictionary *userInfo, void (^completionHandler)(UIBackgroundFetchResult)) {
        completionHandler(UIBackgroundFetchResultNoData);
      };
#endif  // (TARGET_OS_IOS || TARGET_OS_TV) && !TARGET_OS_MACCATALYST

  [GULApplication sharedApplication].delegate = appDelegate;
  [GULAppDelegateSwizzler proxyOriginalDelegateIncludingAPNSMethods];
  [GULAppDelegateSwizzler registerAppDelegateInterceptor:interceptor];

  SEL didRegisterSEL = @selector(application:didRegisterForRemoteNotificationsWithDeviceToken:);
  XCTAssertTrue([appDelegate respondsToSelector:didRegisterSEL]);

  id<GULApplicationDelegate> proxiedDelegate = (id<GULApplicationDelegate>)appDelegate;
  [proxiedDelegate application:application
      didRegisterForRemoteNotificationsWithDeviceToken:[NSData data]];

  __block BOOL interceptorCalled = NO;
  dispatch_sync(interceptor.syncQueue, ^{
    interceptorCalled = interceptor.isApplicationDidRegisterForRemoteNotificationsCalled;
  });
  XCTAssertTrue(interceptorCalled);
  XCTAssertFalse(appDelegate.forwardingTargetQueried);
  XCTAssertFalse(appDelegate.forwardingTarget.didRegisterCalled);

#if (TARGET_OS_IOS || TARGET_OS_TV) && !TARGET_OS_MACCATALYST
  SEL didReceiveSEL = @selector(application:didReceiveRemoteNotification:fetchCompletionHandler:);
  XCTAssertTrue([appDelegate respondsToSelector:didReceiveSEL]);

  XCTestExpectation *completionCalled = [self expectationWithDescription:@"Completion called"];
  [proxiedDelegate application:application
      didReceiveRemoteNotification:@{@"test" : @"test"}
            fetchCompletionHandler:^(UIBackgroundFetchResult result) {
              XCTAssertEqual(result, UIBackgroundFetchResultNoData);
              [completionCalled fulfill];
            }];
  [self waitForExpectations:@[ completionCalled ] timeout:1];
  XCTAssertFalse(appDelegate.forwardingTargetQueried);
  XCTAssertFalse(appDelegate.forwardingTarget.didReceiveCalled);
#endif  // (TARGET_OS_IOS || TARGET_OS_TV) && !TARGET_OS_MACCATALYST

  // Once the real class reports YES (e.g., a plugin registered), forwarding resumes.
  appDelegate.reportsSelector = YES;
  [proxiedDelegate application:application
      didRegisterForRemoteNotificationsWithDeviceToken:[NSData data]];
  XCTAssertTrue(appDelegate.forwardingTargetQueried);
  XCTAssertTrue(appDelegate.forwardingTarget.didRegisterCalled);
}

/** Standard App Delegates that inherit NSObject's -respondsToSelector: and -class don't need the
 *  proxy subclass to override -respondsToSelector:.
 */
- (void)testStandardAppDelegateDoesNotOverrideRespondsToSelector {
  GULEmptyTestAppDelegate *appDelegate = [[GULEmptyTestAppDelegate alloc] init];
  [GULApplication sharedApplication].delegate = appDelegate;
  [GULAppDelegateSwizzler proxyOriginalDelegateIncludingAPNSMethods];

  IMP delegateIMP =
      class_getMethodImplementation(object_getClass(appDelegate), @selector(respondsToSelector:));
  IMP nsObjectIMP = class_getMethodImplementation([NSObject class], @selector(respondsToSelector:));
  XCTAssertEqual(delegateIMP, nsObjectIMP);
  XCTAssertTrue([appDelegate
      respondsToSelector:@selector(application:didRegisterForRemoteNotificationsWithDeviceToken:)]);
  XCTAssertFalse([appDelegate respondsToSelector:@selector(someArbitraryMethod)]);
}

/** -proxy_respondsToSelector: must not trigger +resolveInstanceMethod: when checking whether the
 *  proxy subclass added a selector.
 */
- (void)testProxyRespondsToSelectorDoesNotTriggerResolveInstanceMethod {
  [GULResolveCountingTestAppDelegate resetResolveCount];
  GULResolveCountingTestAppDelegate *appDelegate = [[GULResolveCountingTestAppDelegate alloc] init];
  [GULApplication sharedApplication].delegate = appDelegate;
  [GULAppDelegateSwizzler proxyOriginalDelegateIncludingAPNSMethods];

  XCTAssertFalse([appDelegate respondsToSelector:@selector(someArbitraryMethod)]);
  XCTAssertEqual([GULResolveCountingTestAppDelegate resolveCountForArbitraryMethod], 0);
}

@end
