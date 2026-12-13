import SwiftUI

/// 连接页：输入/修改服务器地址、测试连接、拉取视频后进入播放页
struct ContentView: View {
    @State private var host: String = ServerConfig.host
    @State private var port: String = ServerConfig.port
    @State private var status: String = ""
    @State private var busy: Bool = false
    @State private var videos: [Video] = []
    @State private var showFeed: Bool = false

    var body: some View {
        ZStack {
            // 背景渐变
            LinearGradient(gradient: Gradient(colors: [Color(.systemBackground), Color(.secondarySystemBackground)]),
                           startPoint: .top, endPoint: .bottom)
                .ignoresSafeArea()

            ScrollView {
                VStack(spacing: 24) {
                    // 顶部标识
                    VStack(spacing: 8) {
                        ZStack {
                            RoundedRectangle(cornerRadius: 20)
                                .fill(LinearGradient(gradient: Gradient(colors: [.purple, .pink]), startPoint: .topLeading, endPoint: .bottomTrailing))
                                .frame(width: 76, height: 76)
                            Image(systemName: "play.rectangle.fill")
                                .font(.system(size: 34))
                                .foregroundColor(.white)
                        }
                        Text("映小盒").font(.title.bold())
                        Text("本地视频 · 竖屏播放").font(.subheadline).foregroundColor(.secondary)
                    }
                    .padding(.top, 32)

                    // 表单
                    VStack(alignment: .leading, spacing: 16) {
                        Label("服务器地址", systemImage: "server.rack")
                            .font(.headline)
                        TextField("192.168.1.15", text: $host)
                            .textFieldStyle(.roundedBorder)
                            .autocapitalization(.none)
                            .disableAutocorrection(true)
                            .keyboardType(.URL)

                        Label("端口", systemImage: "number")
                            .font(.headline)
                        TextField("8080", text: $port)
                            .textFieldStyle(.roundedBorder)
                            .keyboardType(.numberPad)

                        Text("当前地址：\(ServerConfig.baseURL)\n手机需与服务器电脑在同一 WiFi")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                    .padding()
                    .background(RoundedRectangle(cornerRadius: 16).fill(Color(.secondarySystemBackground)))

                    // 连接按钮
                    Button(action: connectTapped) {
                        HStack {
                            if busy { ProgressView().progressViewStyle(.circular) }
                            Text(busy ? "连接中…" : "连接服务器")
                                .fontWeight(.semibold)
                        }
                        .frame(maxWidth: .infinity)
                        .padding()
                        .background(LinearGradient(gradient: Gradient(colors: [.purple, .pink]), startPoint: .leading, endPoint: .trailing))
                        .foregroundColor(.white)
                        .cornerRadius(14)
                    }
                    .disabled(busy)

                    if !status.isEmpty {
                        Text(status)
                            .font(.subheadline)
                            .foregroundColor(status.contains("失败") || status.contains("没有") ? .red : .secondary)
                            .multilineTextAlignment(.center)
                    }

                    Spacer(minLength: 40)
                }
                .padding(.horizontal, 24)
            }
        }
        .fullScreenCover(isPresented: $showFeed) {
            VideoFeedView(videos: videos)
        }
        .onAppear {
            // 进入时静默测试一次连接，能连上就直接提示
            trySilentConnect()
        }
    }

    private func connectTapped() {
        ServerConfig.host = host
        ServerConfig.port = port
        busy = true
        status = ""
        VideoAPI.fetchVideos { result in
            DispatchQueue.main.async {
                busy = false
                switch result {
                case .success(let list):
                    if list.isEmpty {
                        status = "连接成功，但服务器里没有视频（请先添加扫描文件夹）"
                    } else {
                        status = "已连接，共 \(list.count) 个视频"
                        videos = list
                        showFeed = true
                    }
                case .failure(let err):
                    status = "连接失败：\(err.localizedDescription)"
                }
            }
        }
    }

    private func trySilentConnect() {
        VideoAPI.fetchVideos { result in
            DispatchQueue.main.async {
                if case .success(let list) = result, !list.isEmpty {
                    status = "已就绪，共 \(list.count) 个视频，点按钮开始播放"
                }
            }
        }
    }
}
