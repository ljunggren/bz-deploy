// Delete a Boozang project and every document that references it.
//
// Reimplements the cascade in _projects.js:482 (_users._removeFromProject,
// _versions._fullDelete, requirements, docs, versionhistories, project doc)
// and additionally sweeps the collections that cascade leaves orphaned:
// reports, trends, commits, operationlogs, screenshots.
//
// Usage (dry run is the default):
//   mongosh "<uri>" --quiet --eval 'var PROJECT_ID="...", PROJECT_NAME="...";' delete-project.js
//   ...append  var APPLY=true;  to actually delete.
//
// The target mongod is standalone, so there are NO transactions: this is a
// sequence of independent deleteMany calls. Dependents go first and the
// project document goes last, so an interrupted run leaves the project still
// discoverable and the script re-runnable.

var PROJECT_ID = typeof PROJECT_ID !== "undefined" ? PROJECT_ID : null;
var PROJECT_NAME = typeof PROJECT_NAME !== "undefined" ? PROJECT_NAME : null;
var APPLY = typeof APPLY !== "undefined" ? APPLY : false;
var DBNAME = typeof DBNAME !== "undefined" ? DBNAME : "boozang-production";

if (!PROJECT_ID || !PROJECT_NAME) {
  print("ERROR: PROJECT_ID and PROJECT_NAME are both required.");
  quit(1);
}

var d = db.getSiblingDB(DBNAME);
var oid = ObjectId(PROJECT_ID);
var project = d.projects.findOne({ _id: oid });

// Guard: refuse unless the id resolves to the exact name the caller expects.
// `Audit` (67a3cab8bf9d4849b0b28085) was created minutes before AuditDashboard
// and has a near-identical name, so the id alone is not a safe key.
if (!project) {
  print("ERROR: no project with _id " + PROJECT_ID + " in " + DBNAME);
  quit(1);
}
if (project.name !== PROJECT_NAME) {
  print("ERROR: name mismatch. _id " + PROJECT_ID + ' is "' + project.name + '", expected "' + PROJECT_NAME + '"');
  quit(1);
}

var versionIds = (project.versions || []).map(function (v) { return v._id || v; });
var projectMapKey = "projectMap.p" + project.code;

// Ordered dependents-first. Each entry: label, collection, filter.
// The zero-count collections are kept as defensive no-ops: they carry a
// project reference in their schema even though this project has none today.
var steps = [
  { label: "versions", col: "versions", filter: { _id: { $in: versionIds } } },
  { label: "requirements", col: "requirements", filter: { _id: project.requirement } },
  { label: "docs", col: "docs", filter: { projectId: oid } },
  { label: "versionhistories", col: "versionhistories", filter: { project: oid } },
  { label: "reports", col: "reports", filter: { project: oid } },
  { label: "trends", col: "trends", filter: { project: oid } },
  { label: "commits", col: "commits", filter: { project: oid } },
  { label: "operationlogs", col: "operationlogs", filter: { project: oid } },
  { label: "screenshots", col: "screenshots", filter: { projectId: oid } },
  { label: "testlogs", col: "testlogs", filter: { project: oid } },
  { label: "trs", col: "trs", filter: { project: oid } },
  { label: "rootcauses", col: "rootcauses", filter: { projectId: oid } },
  { label: "lasttestperformances", col: "lasttestperformances", filter: { projectId: oid } },
  { label: "testperformancelists", col: "testperformancelists", filter: { projectId: oid } }
];

print("=== " + (APPLY ? "APPLY" : "DRY RUN") + "  db=" + DBNAME);
print('project: "' + project.name + '"  _id=' + project._id + "  code=" + project.code);
print("created: " + project._id.getTimestamp().toISOString() + "  status=" + project.status);
print("");

var total = 0;
steps.forEach(function (s) {
  var n = d.getCollection(s.col).countDocuments(s.filter);
  total += n;
  var line = "  " + s.label.padEnd(22) + String(n).padStart(7);
  if (APPLY && n > 0) {
    var res = d.getCollection(s.col).deleteMany(s.filter);
    line += "   deleted=" + res.deletedCount;
  }
  print(line);
});

// Project membership: $unset the per-project key from each member's projectMap.
var memberFilter = {};
memberFilter[projectMapKey] = { $exists: true };
var members = d.users.countDocuments(memberFilter);
var unsetDoc = {};
unsetDoc[projectMapKey] = "";
var memberLine = "  " + ("users." + projectMapKey).padEnd(22) + String(members).padStart(7);
if (APPLY && members > 0) {
  var ures = d.users.updateMany(memberFilter, { $unset: unsetDoc });
  memberLine += "   updated=" + ures.modifiedCount;
}
print(memberLine);

// Project document last.
var projLine = "  " + "projects".padEnd(22) + "      1";
if (APPLY) {
  var pres = d.projects.deleteOne({ _id: oid });
  projLine += "   deleted=" + pres.deletedCount;
}
print(projLine);

print("");
print("referencing documents: " + total + "  (+1 project, " + members + " member records)");
if (!APPLY) {
  print("DRY RUN - nothing was deleted. Re-run with APPLY=true to execute.");
} else {
  var left = d.projects.countDocuments({ _id: oid });
  print("verify: project docs remaining = " + left);
}
