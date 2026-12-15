import Foundation
import GameProbe

/// The Dropbox target of SPEC 9.2, the first OAuth provider.
///
/// Hand-rolled REST over the one background session of 7.3, with
/// AppAuth for the sign-in. 9.2 bends the standing preference for
/// proven libraries on purpose: SwiftyDropbox would bring a second
/// background-session stack beside Empo's own, for six endpoints.
///
/// The rules a test can reach live in `Dropbox`, inside GameProbe:
/// the framing, the paging, the batch limit, and the error map. This
/// file needs an account.
///
/// App-folder access scopes every path to `/Apps/Empo`, so the target
/// sees nothing else in the account and the descriptor carries an
/// empty root.
actor DropboxTarget: BackupProvider, AccountReading {

    nonisolated let capabilities = Dropbox.capabilities

    private let tokens: OAuthTokenStore
    private let gate = TransferGate()

    /// Every path this process committed. Dropbox commits an upload
    /// before it answers, so a committed path is durable, per 8.5.
    private var committed: Set<String> = []

    init(tokens: OAuthTokenStore) {
        self.tokens = tokens
    }

    // MARK: - The six operations

    func list(prefix: String) async throws(BackupProviderError) -> [RemoteObject] {
        try await gate.request { () async throws(BackupProviderError) -> [RemoteObject] in
            try await self.everyPage(under: prefix)
        }
    }

    func put(localFile: URL, path: String) async throws(BackupProviderError) {
        // Before any byte moves, per 8.3. A file over the limit is a
        // permanent refusal and no amount of space makes it fit.
        let size = try UploadStaging.fileSize(at: localFile)
        if let rejection = capabilities.rejection(forFileOfSize: size) { throw rejection }

        try await gate.transfer { () async throws(BackupProviderError) in
            switch Dropbox.uploadPlan(forFileOfSize: size) {
            case .single:
                try await self.uploadWhole(localFile, to: path)
            case .session(let chunks):
                try await self.uploadSession(localFile, to: path, size: size, chunks: chunks)
            }
        }
        committed.insert(path)
    }

    /// Whether the object is durable, per 8.5.
    ///
    /// Dropbox commits before it answers, so a `put` that returned is
    /// already durable. A new process holds no record of that, and
    /// the list is what tells it.
    func confirm(path: String) async throws(BackupProviderError) -> PutConfirmation {
        if committed.contains(path) { return .confirmed }
        let objects = try await list(prefix: path)
        guard objects.contains(where: { $0.path == path }) else {
            throw BackupProviderError.notFound
        }
        committed.insert(path)
        return .confirmed
    }

    func get(path: String, localFile: URL) async throws(BackupProviderError) {
        try await gate.transfer { () async throws(BackupProviderError) in
            let argument = try Self.json(["path": Dropbox.apiPath(for: path)])
            var request = try await self.contentRequest(.download, argument: argument)
            // A download sends no body, and Dropbox refuses a content
            // type it did not ask for.
            request.setValue(nil, forHTTPHeaderField: "Content-Type")

            let answer = try await self.tokens.send(request) { request throws(BackupProviderError) in
                try await BackupTransferSession.shared.download(request, to: localFile, path: path)
            }
            guard answer.isSuccess else { throw Self.error(answer) }
        }
    }

    func delete(paths: [String]) async throws(BackupProviderError) {
        for batch in Dropbox.deleteBatches(paths: paths) {
            try await gate.request { () async throws(BackupProviderError) in
                try await self.deleteOneBatch(batch)
            }
            for path in batch { committed.remove(path) }
        }
    }

    /// The used bytes and the limit, per 9.2. Dropbox answers a space
    /// query, so `canQueryQuota` is true.
    func quota() async throws(BackupProviderError) -> QuotaReading? {
        try await gate.request { () async throws(BackupProviderError) -> QuotaReading? in
            // The endpoint takes no argument and refuses a body.
            var request = try await self.apiRequest(.spaceUsage)
            request.httpBody = nil
            request.setValue(nil, forHTTPHeaderField: "Content-Type")

            let answer = try await api(request)
            guard answer.isSuccess else { throw Self.error(answer) }
            return Dropbox.quota(fromBody: answer.body)
        }
    }

    func account(onAnyNetwork: Bool) async -> BackupAccount? {
        // Like `get_space_usage`, the endpoint refuses a body.
        guard var request = try? apiRequest(.currentAccount) else { return nil }
        request.setValue(nil, forHTTPHeaderField: "Content-Type")
        guard let answer = try? await api(request, onAnyNetwork: onAnyNetwork), answer.isSuccess
        else { return nil }
        return Dropbox.account(fromBody: answer.body)
    }

    // MARK: - list_folder

    private func everyPage(under prefix: String) async throws(BackupProviderError) -> [RemoteObject] {
        var pages: [DropboxListPage] = []
        var request = try apiRequest(.listFolder)
        request.httpBody = Data(
            try Self.json([
                "path": Dropbox.listFolder(forPrefix: prefix),
                "recursive": true,
                "include_deleted": false,
            ]).utf8)

        while true {
            let answer = try await api(request)
            guard answer.isSuccess else {
                // A folder that is not there holds no object, and 8.1
                // says an empty answer, not an error.
                if Self.error(answer) == .notFound { return [] }
                throw Self.error(answer)
            }
            guard let page = Dropbox.page(fromBody: answer.body) else {
                throw BackupProviderError.rejected(message: "Dropbox sent a reply Empo can't read")
            }
            pages.append(page)
            guard page.hasMore else { break }

            request = try apiRequest(.listFolderContinue)
            request.httpBody = Data(try Self.json(["cursor": page.cursor]).utf8)
        }
        return Dropbox.objects(fromPages: pages, prefix: prefix)
    }

    // MARK: - Upload

    /// The commit argument. `overwrite` is what makes a second run of
    /// the same blob land on the same path, and `autorename` false is
    /// what keeps Dropbox from inventing a second name.
    private static func commit(path: String) -> [String: Any] {
        [
            "path": Dropbox.apiPath(for: path),
            "mode": "overwrite",
            "autorename": false,
            "mute": true,
            "strict_conflict": false,
        ]
    }

    private func uploadWhole(_ localFile: URL, to path: String) async throws(BackupProviderError) {
        let request = try contentRequest(
            .upload, argument: try Self.json(Self.commit(path: path)))
        let answer = try await upload(
            file: localFile, request: request, path: path)
        guard answer.isSuccess else { throw Self.error(answer) }
    }

    /// The session path of 9.2. Nothing appears at the target path
    /// until `finish` commits, which is how this meets 8.2.
    private func uploadSession(
        _ localFile: URL, to path: String, size: Int64, chunks: [UploadChunk]
    ) async throws(BackupProviderError) {
        let scratch = UploadStaging.scratchDirectory("dropbox")
        defer { try? FileManager.default.removeItem(at: scratch) }

        let store = dropboxUploadSessions
        let targetId = tokens.targetId
        var left = chunks
        var sessionId: String?
        var offset: Int64 = 0
        var startedAt = Date()
        var resumed = false

        // A chunked upload needs the app to run code between chunks,
        // and iOS ends a suspended app whenever it wants. Carry on
        // from the cursor the last process wrote, per 9.2.
        if let saved = await store.record(targetId: targetId, path: path, fileSize: size) {
            sessionId = saved.sessionId
            offset = saved.offset
            startedAt = saved.startedAt
            resumed = true
            left = Dropbox.chunks(ofFileSize: size, from: saved.offset)
            BackupLog.line(
                "DropboxTarget",
                "the upload carries on from \(saved.offset) of \(size) bytes")
        }

        while let chunk = left.first {
            let piece = try UploadStaging.piece(
                of: localFile, offset: chunk.offset, length: chunk.length,
                named: "chunk-\(chunk.offset)", in: scratch)
            defer { try? FileManager.default.removeItem(at: piece) }

            let answer: HTTPAnswer
            if let sessionId {
                let argument = try Self.json([
                    "cursor": ["session_id": sessionId, "offset": chunk.offset],
                    "close": false,
                ])
                answer = try await upload(
                    file: piece,
                    request: try contentRequest(.uploadSessionAppend, argument: argument),
                    path: path)
            } else {
                answer = try await upload(
                    file: piece,
                    request: try contentRequest(
                        .uploadSessionStart, argument: try Self.json(["close": false])),
                    path: path)
            }

            if answer.isSuccess {
                if sessionId == nil {
                    guard let opened = Self.sessionId(inBody: answer.body) else {
                        throw BackupProviderError.rejected(
                            message: "Dropbox opened no upload session")
                    }
                    sessionId = opened
                }
                offset = chunk.endOffset
                left.removeFirst()
                if let sessionId {
                    await store.remember(
                        DropboxUploadSession(
                            sessionId: sessionId, offset: offset,
                            fileSize: size, startedAt: startedAt),
                        targetId: targetId, path: path)
                }
                continue
            }

            // A session Dropbox cannot find is gone, and every byte
            // with it. Drop the cursor and open a new session.
            if sessionId != nil,
                DropboxUploadSession.isDead(
                    errorSummary: Dropbox.errorSummary(inBody: answer.body))
            {
                await store.forget(targetId: targetId, path: path)
                sessionId = nil
                offset = 0
                startedAt = Date()
                left = chunks
                continue
            }

            // Dropbox says where the session really stands. Starting
            // again from zero would cost every byte already sent.
            guard let corrected = Dropbox.correctedOffset(inBody: answer.body),
                sessionId != nil, corrected != chunk.offset
            else {
                throw Self.error(answer)
            }
            offset = corrected
            left = Dropbox.chunks(ofFileSize: size, from: corrected)
        }

        guard let sessionId else {
            await store.forget(targetId: targetId, path: path)
            throw BackupProviderError.rejected(message: "Dropbox opened no upload session")
        }
        let answer = try await finish(
            sessionId: sessionId, offset: offset, path: path, scratch: scratch)
        if answer.isSuccess {
            // The commit landed, so the cursor names nothing now.
            await store.forget(targetId: targetId, path: path)
            return
        }
        guard
            DropboxUploadSession.finishLostTheCursor(
                errorSummary: Dropbox.errorSummary(inBody: answer.body))
        else {
            throw Self.error(answer)
        }
        await store.forget(targetId: targetId, path: path)
        // A saved cursor can name a session that already committed,
        // when the process died before the forget. One fresh upload
        // follows. A session this run opened gets no second try.
        guard resumed else { throw Self.error(answer) }
        try await uploadSession(localFile, to: path, size: size, chunks: chunks)
    }

    private func finish(
        sessionId: String, offset: Int64, path: String, scratch: URL
    ) async throws(BackupProviderError) -> HTTPAnswer {
        let argument = try Self.json([
            "cursor": ["session_id": sessionId, "offset": offset],
            "commit": Self.commit(path: path),
        ])
        // `finish` sends no bytes, and a background upload wants a
        // file, so it gets an empty one.
        let empty = scratch.appendingPathComponent("finish")
        guard (try? Data().write(to: empty)) != nil else {
            throw BackupProviderError.rejected(message: "this device could not stage the commit")
        }
        defer { try? FileManager.default.removeItem(at: empty) }

        return try await upload(
            file: empty,
            request: try contentRequest(.uploadSessionFinish, argument: argument),
            path: path)
    }

    // MARK: - delete_batch

    /// How long the poll of an async delete waits before it leaves
    /// the rest for the next pass.
    private static let deleteJobWait: TimeInterval = 60
    private static let deleteJobPollWait: TimeInterval = 1

    private func deleteOneBatch(_ paths: [String]) async throws(BackupProviderError) {
        var request = try apiRequest(.deleteBatch)
        request.httpBody = Data(
            try Self.json([
                "entries": paths.map { ["path": Dropbox.apiPath(for: $0)] }
            ]).utf8)

        let answer = try await api(request)
        guard answer.isSuccess else { throw Self.error(answer) }

        switch Dropbox.deleteBatchState(inBody: answer.body) {
        case .done, .running(jobId: nil):
            return
        case .failed(let error):
            throw error
        case .running(jobId: let job?):
            try await waitForDelete(job: job)
        }
    }

    /// Dropbox has no callback for this job. `delete_batch/check` is
    /// the only way to learn its result:
    /// https://www.dropbox.com/developers/documentation/http/documentation#files-delete_batch-check
    private func waitForDelete(job: String) async throws(BackupProviderError) {
        var left = Self.deleteJobWait
        while left > 0 {
            var request = try apiRequest(.deleteBatchCheck)
            request.httpBody = Data(try Self.json(["async_job_id": job]).utf8)

            let answer = try await api(request)
            guard answer.isSuccess else { throw Self.error(answer) }
            switch Dropbox.deleteBatchState(inBody: answer.body) {
            case .done: return
            case .failed(let error): throw error
            case .running: break
            }

            try? await Task.sleep(for: .seconds(Self.deleteJobPollWait))
            left -= Self.deleteJobPollWait
        }
        // The next pass sends the delete again. A path that is
        // already gone then counts as deleted.
        throw BackupProviderError.throttled(retryAfter: Dropbox.defaultRetryAfter)
    }

    // MARK: - The requests

    private func apiRequest(
        _ endpoint: Dropbox.Endpoint
    ) throws(BackupProviderError) -> URLRequest {
        guard let url = endpoint.url else {
            throw BackupProviderError.rejected(message: "Empo built no URL for \(endpoint)")
        }
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        return request
    }

    private func contentRequest(
        _ endpoint: Dropbox.Endpoint, argument: String
    ) throws(BackupProviderError) -> URLRequest {
        guard let url = endpoint.url else {
            throw BackupProviderError.rejected(message: "Empo built no URL for \(endpoint)")
        }
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/octet-stream", forHTTPHeaderField: "Content-Type")
        request.setValue(Dropbox.headerSafe(argument), forHTTPHeaderField: "Dropbox-API-Arg")
        return request
    }

    private func api(
        _ request: URLRequest, onAnyNetwork: Bool = false
    ) async throws(BackupProviderError) -> HTTPAnswer {
        try await tokens.send(request) { request throws(BackupProviderError) in
            try await BackupAPISession.shared.send(request, onAnyNetwork: onAnyNetwork)
        }
    }

    private func upload(
        file: URL, request: URLRequest, path: String
    ) async throws(BackupProviderError) -> HTTPAnswer {
        try await tokens.send(request) { request throws(BackupProviderError) in
            try await BackupTransferSession.shared.upload(file: file, request: request, path: path)
        }
    }

    // MARK: - The bodies

    private static func error(_ answer: HTTPAnswer) -> BackupProviderError {
        Dropbox.error(
            status: answer.status,
            errorSummary: Dropbox.errorSummary(inBody: answer.body),
            retryAfterHeader: answer.retryAfterHeader)
    }

    private static func json(_ value: Any) throws(BackupProviderError) -> String {
        guard JSONSerialization.isValidJSONObject(value),
            let data = try? JSONSerialization.data(withJSONObject: value, options: [.sortedKeys]),
            let text = String(bytes: data, encoding: .utf8)
        else {
            throw .rejected(message: String(localized: "Empo couldn't send a request to Dropbox. Try again."))
        }
        return text
    }

    private static func sessionId(inBody body: Data) -> String? {
        field("session_id", inBody: body) as? String
    }

    private static func field(_ name: String, inBody body: Data) -> Any? {
        guard let root = try? JSONSerialization.jsonObject(with: body) as? [String: Any] else {
            return nil
        }
        return root[name]
    }
}
