import SwiftUI

/// SwiftUI port of `LoginActivity` (activity_login).
struct LoginView: View {
    @ObservedObject private var session = AuthSession.shared

    @State private var userId = ""
    @State private var password = ""
    @State private var isLoading = false
    @State private var errorMessage: String?

    var body: some View {
        VStack(spacing: 24) {
            Spacer()

            // Logo / title
            VStack(spacing: 8) {
                Image(systemName: "location.circle.fill")
                    .font(.system(size: 72))
                    .foregroundStyle(.indigo)
                Text("FFM Field Force")
                    .font(.largeTitle.bold())
                Text("Sign in to continue")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }

            // Fields
            VStack(spacing: 14) {
                TextField("User ID", text: $userId)
                    .textContentType(.username)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .textFieldStyle(.roundedBorder)

                SecureField("Password", text: $password)
                    .textContentType(.password)
                    .textFieldStyle(.roundedBorder)
            }

            if let errorMessage {
                Text(errorMessage)
                    .font(.footnote)
                    .foregroundStyle(.red)
                    .multilineTextAlignment(.center)
            }

            // Login button
            Button {
                Task { await submit() }
            } label: {
                Group {
                    if isLoading {
                        ProgressView().tint(.white)
                    } else {
                        Text("Login").bold()
                    }
                }
                .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.large)
            .disabled(isLoading || userId.trimmingCharacters(in: .whitespaces).isEmpty
                      || password.trimmingCharacters(in: .whitespaces).isEmpty)

            Spacer()
        }
        .padding(24)
    }

    private func submit() async {
        let uid = userId.trimmingCharacters(in: .whitespaces)
        let pwd = password.trimmingCharacters(in: .whitespaces)

        guard !uid.isEmpty, !pwd.isEmpty else {
            errorMessage = "Please enter both User ID and Password"
            return
        }

        isLoading = true
        errorMessage = nil

        do {
            let ud = try await LoginService().login(userId: uid, password: pwd)
            // Save session (30 days) — root view switches to TrackingView automatically.
            session.save(userId: uid, ud: ud)
        } catch let e as LoginError {
            errorMessage = e.message
        } catch {
            errorMessage = "Network error"
        }

        isLoading = false
    }
}

#Preview {
    LoginView()
}
