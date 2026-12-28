/// Answers in the form of the LTA API guide, with made up values.
library;

const String busArrivalSample = '''
{"BusStopCode":"10001","Services":[
 {"ServiceNo":"1","Operator":"SBST",
  "NextBus":{"OriginCode":"10001","DestinationCode":"10004",
   "EstimatedArrival":"2026-12-28T12:05:00+08:00","Monitored":1,
   "Latitude":"1.3","Longitude":"103.8","VisitNumber":"1","Load":"SEA",
   "Feature":"WAB","Type":"DD"},
  "NextBus2":{"EstimatedArrival":"2026-12-28T12:15:00+08:00","Monitored":0,
   "Latitude":"0","Longitude":"0","Load":"LSD","Feature":"","Type":"BD"},
  "NextBus3":{"EstimatedArrival":"","Monitored":0}},
 {"ServiceNo":"","NextBus":{"EstimatedArrival":"2026-12-28T12:05:00+08:00"}},
 {"ServiceNo":"2","NextBus":"none",
  "NextBus2":{"EstimatedArrival":"2026-12-28T12:07:00+08:00",
   "Latitude":200,"Longitude":103.8,"Load":"XX","Type":"YY","Monitored":"1"}}
]}
''';

const String stopsPage = '''
{"value":[
 {"BusStopCode":"10001","RoadName":"Sample Road","Description":"Stop A",
  "Latitude":1.3,"Longitude":103.8},
 {"BusStopCode":"10002","RoadName":"Sample Road","Description":"",
  "Latitude":1.3,"Longitude":103.8036},
 {"BusStopCode":"","Latitude":1.3,"Longitude":103.8},
 {"BusStopCode":"10009","Latitude":0,"Longitude":0},
 "junk"
]}
''';

const String servicesPage = '''
{"value":[
 {"ServiceNo":"1","AM_Peak_Freq":"8-10","AM_Offpeak_Freq":"10-12",
  "PM_Peak_Freq":"8-12","PM_Offpeak_Freq":"12-15"},
 {"ServiceNo":""}
]}
''';

const String routesPage = '''
{"value":[
 {"ServiceNo":"1","Direction":1,"StopSequence":2,"BusStopCode":"10002",
  "Distance":0.4,"WD_FirstBus":"0533","WD_LastBus":"2330",
  "SAT_FirstBus":"0600","SAT_LastBus":"2330",
  "SUN_FirstBus":"-","SUN_LastBus":"-"},
 {"ServiceNo":"1","Direction":1,"StopSequence":1,"BusStopCode":"10001",
  "Distance":-1,"WD_FirstBus":"0530","WD_LastBus":"2330"},
 {"ServiceNo":"1","Direction":0,"StopSequence":1,"BusStopCode":"10001"},
 {"ServiceNo":"","Direction":1,"StopSequence":1,"BusStopCode":"10001"}
]}
''';

const String trainDisrupted = '''
{"value":{"Status":2,"AffectedSegments":[{"Line":"NEL"},{"Line":""}],
 "Message":[{"Content":"Free bus rides"},{"Content":""}]}}
''';

const String trainNormal =
    '{"value":{"Status":1,"AffectedSegments":[],"Message":[]}}';

const String floods = '''
{"value":[
 {"headline":"Flash Flood Alert","description":"Sample Road","msgType":"Alert",
  "expires":"2026-12-29T00:00:00+08:00"},
 {"headline":"Old","expires":"2026-12-01T00:00:00+08:00"},
 {"headline":"Gone","msgType":"Cancel"},
 {"headline":""}
]}
''';

const String bundle = '''
{"date":"2026-12-28",
 "stops":[["10001","Stop A","",1.3,103.8],["10002","Stop B","",1.3,103.8036],
  ["10003","","",1.3,103.81],["short"]],
 "patterns":[{"s":"1","d":1,"stops":["10001","10002","99999"],
   "path":"_|znF_iurR?wHHH"},
  {"s":"2","d":1,"stops":["99999"],"path":""},
  {"s":"","d":1,"stops":["10001"]},
  {"s":"3","d":0,"stops":["10001"]},
  {"s":"4","d":1,"stops":"x"},
  {"s":"5","d":1,"stops":["10001"],"path":"?"}],
 "places":[["Sample Mall",1.3,103.8],["",1.3,103.8],["x"]]}
''';
