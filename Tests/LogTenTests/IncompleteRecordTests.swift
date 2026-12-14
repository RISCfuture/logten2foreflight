import CoreData
import LogTen
import Testing

@MainActor
struct `Reading incomplete records` {
  @Test(arguments: Gap.allCases, SyntheticLogbook.Schema.available)
  func `skips the incomplete record and keeps the rest`(
    _ gap: Gap,
    schema: SyntheticLogbook.Schema
  ) async throws {
    let logbook = try SyntheticLogbook(schema: schema)
    logbook.addFlight(in: logbook.addAircraft(tailNumber: "N10000"))
    logbook.addFlight(in: logbook.addAircraft(with: gap), hasDate: gap != .flightWithoutDate)

    let result = try await logbook.read()

    #expect(await result.flights.map(\.aircraft?.tailNumber) == ["N10000"])
    #expect(await result.aircraft.count == (gap.keepsAircraft ? 2 : 1))
  }

  enum Gap: CaseIterable, Sendable {
    case flightWithoutDate
    case aircraftWithoutTailNumber
    case aircraftWithoutType
    case aircraftTypeWithoutCategory

    var keepsAircraft: Bool { self == .flightWithoutDate }
  }
}

extension SyntheticLogbook {
  fileprivate func addAircraft(with gap: `Reading incomplete records`.Gap) -> NSManagedObject {
    addAircraft(
      tailNumber: gap == .aircraftWithoutTailNumber ? nil : "N20000",
      hasType: gap != .aircraftWithoutType,
      typeHasCategory: gap != .aircraftTypeWithoutCategory
    )
  }
}
