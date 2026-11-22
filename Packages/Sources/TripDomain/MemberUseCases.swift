import CoreModel

public struct AddPlaceholderUseCase: Sendable {
    private let members: any MembersRepository
    public init(members: any MembersRepository) { self.members = members }

    public func callAsFunction(_ tripId: TripID, name: String, existing: [TripMember]) async throws {
        guard TripRules.isValidMemberName(name) else { throw AppError(.validation) }
        guard !TripRules.isNameTaken(name, in: existing.filter(\.isActive).map(\.displayName)) else {
            throw AppError(.nameTaken)
        }
        try await members.addPlaceholder(tripId, name: TripRules.trimmed(name))
    }
}

public struct SetNicknameUseCase: Sendable {
    private let members: any MembersRepository
    public init(members: any MembersRepository) { self.members = members }

    public func callAsFunction(_ tripId: TripID, member: MemberID, nickname: String, existing: [TripMember]) async throws {
        guard TripRules.isValidMemberName(nickname) else { throw AppError(.validation) }
        let others = existing.filter { $0.id != member && $0.isActive }.map(\.displayName)
        guard !TripRules.isNameTaken(nickname, in: others) else { throw AppError(.nameTaken) }
        try await members.setNickname(tripId, member: member, nickname: TripRules.trimmed(nickname))
    }
}

/// Server refuses with `memberHasBalance` (details: `amount`) when the member still owes / is owed.
public struct RemoveMemberUseCase: Sendable {
    private let members: any MembersRepository
    public init(members: any MembersRepository) { self.members = members }
    public func callAsFunction(_ tripId: TripID, member: MemberID) async throws {
        try await members.removeMember(tripId, member: member)
    }
}

public struct UnassignMemberUseCase: Sendable {
    private let members: any MembersRepository
    public init(members: any MembersRepository) { self.members = members }
    public func callAsFunction(_ trip: Trip, member: TripMember) async throws {
        guard trip.status != .settled else { throw AppError(.tripLocked) }
        guard member.isClaimed else { throw AppError(.validation) }
        try await members.unassign(trip.id, member: member.id)
    }
}

public struct MergePlaceholderUseCase: Sendable {
    private let members: any MembersRepository
    public init(members: any MembersRepository) { self.members = members }
    public func callAsFunction(_ tripId: TripID, placeholder: TripMember, into member: TripMember) async throws {
        guard placeholder.isPlaceholder, !member.isPlaceholder else { throw AppError(.validation) }
        try await members.mergePlaceholder(tripId, placeholder: placeholder.id, into: member.id)
    }
}

public struct ApproveJoinRequestUseCase: Sendable {
    private let members: any MembersRepository
    public init(members: any MembersRepository) { self.members = members }
    public func callAsFunction(_ id: JoinRequestID) async throws { try await members.approve(id) }
}

public struct RejectJoinRequestUseCase: Sendable {
    private let members: any MembersRepository
    public init(members: any MembersRepository) { self.members = members }
    public func callAsFunction(_ id: JoinRequestID) async throws { try await members.reject(id) }
}

public struct PreviewJoinUseCase: Sendable {
    private let join: any JoinRepository
    public init(join: any JoinRepository) { self.join = join }
    public func callAsFunction(token: String) async throws -> JoinPreview { try await join.preview(token: token) }
}

/// Either claim an unclaimed placeholder or ask with a new name (unique in the group, FR-MEM-04).
public struct SendJoinRequestUseCase: Sendable {
    public enum Selection: Sendable, Equatable {
        case placeholder(MemberID)
        case newName(String)
    }

    private let join: any JoinRepository
    public init(join: any JoinRepository) { self.join = join }

    public func callAsFunction(_ preview: JoinPreview, selection: Selection) async throws -> JoinRequest {
        switch selection {
        case .placeholder(let member):
            return try await join.sendRequest(token: preview.token, claimMemberId: member, newDisplayName: nil)
        case .newName(let name):
            guard TripRules.isValidMemberName(name) else { throw AppError(.validation) }
            guard !TripRules.isNameTaken(name, in: preview.memberNames) else { throw AppError(.nameTaken) }
            return try await join.sendRequest(token: preview.token, claimMemberId: nil, newDisplayName: TripRules.trimmed(name))
        }
    }
}

public struct CancelJoinRequestUseCase: Sendable {
    private let join: any JoinRepository
    public init(join: any JoinRepository) { self.join = join }
    public func callAsFunction(_ id: JoinRequestID) async throws { try await join.cancelRequest(id) }
}
