//
//  ErosionApp.swift
//  femboycustomise
//
//  App entry. Same exploit plumbing as Erosion, quieter clothes.
//

import SwiftUI
import Combine
import ObjectiveC
import UniformTypeIdentifiers

let device = UIDevice.current
let fm = FileManager.default
var pipe = Pipe()
var sema = DispatchSemaphore(value: 0)

@main
struct FemboyCustomiseApp: App {
    @StateObject private var mgr = ErosionManager.shared
    @State private var currentTab = 0
    @State private var showSplash = true

    init() {
        setvbuf(stdout, nil, _IONBF, 0)
        dup2(pipe.fileHandleForWriting.fileDescriptor, STDOUT_FILENO)

        // fix file picker
        let fixMethod = class_getInstanceMethod(UIDocumentPickerViewController.self, #selector(UIDocumentPickerViewController.fix_init(forOpeningContentTypes:asCopy:)))!
        let origMethod = class_getInstanceMethod(UIDocumentPickerViewController.self, #selector(UIDocumentPickerViewController.init(forOpeningContentTypes:asCopy:)))!
        method_exchangeImplementations(origMethod, fixMethod)
    }

    var body: some Scene {
        WindowGroup {
            ZStack {
                TabView(selection: $currentTab) {
                    ContentView(selectedTab: $currentTab)
                        .tabItem {
                            Label("home", systemImage: "house.fill")
                        }
                        .tag(0)

                    WallpaperLibraryView()
                        .tabItem {
                            Label("tendies", systemImage: "photo.stack.fill")
                        }
                        .tag(1)

                    DialerThemeView()
                        .tabItem {
                            Label("dialer", systemImage: "circle.grid.3x3.fill")
                        }
                        .tag(2)

                    StudioView()
                        .tabItem {
                            Label("studio", systemImage: "square.3.layers.3d")
                        }
                        .tag(3)

                    MoreView()
                        .tabItem {
                            Label("more", systemImage: "ellipsis.circle.fill")
                        }
                        .tag(4)
                }
                .tint(FBTheme.accent)

                if showSplash {
                    FBSplashView()
                        .transition(.opacity)
                        .zIndex(10)
                }

                FBHUDOverlay()
                    .zIndex(100)
            }
            .environmentObject(mgr)
            .preferredColorScheme(.dark)
            .onAppear {
                pipe.fileHandleForReading.readabilityHandler = { fh in
                    let data = fh.availableData

                    if data.isEmpty {
                        fh.readabilityHandler = nil
                        sema.signal()
                        return
                    }

                    guard let text = String(data: data, encoding: .utf8) else {
                        return
                    }

                    DispatchQueue.main.async {
                        mgr.logOutput.append(text)
                    }
                }
                print("")
                print("[*] femboycustomise v\(AppInfo.appVersion) (\(build))")
                print("[*] running on \(UIDevice.current.systemName) \(UIDevice.current.systemVersion), \(machineName())")
                if !isSupported() && !AppInfo.isDebug {
                    Alertinator.shared.alert(
                        title: "this iOS version is not supported",
                        body: AppMsg.unsupported,
                        showCancel: false,
                        actionLabel: "exit",
                        action: { exitinator() }
                    )
                }
                group = wq.getAppGroup()
                if group == WorseQuery.fallbackGroup && !AppInfo.isDebug {
                    Alertinator.shared.alert(
                        title: "app group is missing",
                        body: "femboycustomise could not detect its App Group entitlement, so the exploit will probably fail. this usually happens with LiveContainer, enterprise certificates, or a broken free-account signature. reinstall with SideStore/Impactor using your own Apple ID, and do not change the bundle identifier.",
                        showCancel: false,
                        actionLabel: "i understand",
                        action: {}
                    )
                }
                print("(wq) using app group: \(group)")

                DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) {
                    withAnimation(.easeOut(duration: 0.35)) {
                        showSplash = false
                    }
                }
            }
            .overlay {
                if mgr.shouldRespring {
                    RespringView()
                        .brightness(-1.0)
                        .ignoresSafeArea()
                }
            }
        }
    }
}

extension UIDocumentPickerViewController {
    @objc func fix_init(forOpeningContentTypes contentTypes: [UTType], asCopy: Bool) -> UIDocumentPickerViewController {
        return fix_init(forOpeningContentTypes: contentTypes, asCopy: true)
    }
}
