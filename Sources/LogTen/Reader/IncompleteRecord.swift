import Foundation
import Logging

/// Data missing from a LogTen Pro record that the conversion can't do without.
///
/// The reader skips such a record with a warning instead of failing the whole
/// logbook.
enum IncompleteRecord: Swift.Error {
  case flightWithoutDate
  case flightWithoutConvertibleAircraft
  case aircraftWithoutTailNumber
  case aircraftWithoutType
  case aircraftTypeWithoutCategory

  var warning: Logger.Message {
    switch self {
      case .flightWithoutDate: "Skipping flight with no date"
      case .flightWithoutConvertibleAircraft: "Skipping flight whose aircraft was skipped"
      case .aircraftWithoutTailNumber: "Skipping aircraft with no tail number"
      case .aircraftWithoutType: "Skipping aircraft with no aircraft type"
      case .aircraftTypeWithoutCategory: "Skipping aircraft whose type has no category"
    }
  }
}

extension CNFlight {
  var logMetadata: Logger.Metadata {
    .presentValues([
      "date": flight_flightDate?.formatted(.iso8601.year().month().day()),
      "aircraft": flight_aircraft?.aircraft_aircraftID,
      "from": flight_fromPlace?.place_identifier,
      "to": flight_toPlace?.place_identifier
    ])
  }
}

extension CNAircraft {
  var logMetadata: Logger.Metadata {
    .presentValues([
      "aircraft": aircraft_aircraftID,
      "aircraftType": aircraft_aircraftType?.aircraftType_type
    ])
  }
}

extension Logger.Metadata {
  fileprivate static func presentValues(_ values: [String: String?]) -> Self {
    values.compactMapValues { $0.map(Logger.MetadataValue.string) }
  }
}
