/// Problems found in the files of a project layer.
library;

/// How serious a [ProjectProblem] is.
enum ProblemSeverity {
  /// The entry, block or file is not used.
  error,

  /// Used, or harmless, but worth fixing.
  warning,
}

/// One thing that is wrong with a project file.
class ProjectProblem {
  const ProjectProblem({
    required this.severity,
    required this.file,
    required this.message,
    this.entry = '',
    this.line,
  });

  const ProjectProblem.error(
    String file,
    String message, {
    String entry = '',
    int? line,
  }) : this(
         severity: ProblemSeverity.error,
         file: file,
         message: message,
         entry: entry,
         line: line,
       );

  const ProjectProblem.warning(
    String file,
    String message, {
    String entry = '',
    int? line,
  }) : this(
         severity: ProblemSeverity.warning,
         file: file,
         message: message,
         entry: entry,
         line: line,
       );

  final ProblemSeverity severity;

  /// Project-relative file that holds the problem.
  final String file;

  /// Path inside the file such as `edges[2]`; empty for the file as a whole.
  final String entry;
  final String message;

  /// 1-based line in [file], when it is known.
  final int? line;

  Map<String, Object?> toJson() => {
    'severity': severity.name,
    'file': file,
    'entry': entry,
    'message': message,
    if (line != null) 'line': line,
  };

  @override
  String toString() =>
      '${severity.name}: $file${entry.isEmpty ? '' : ' $entry'}: $message';
}
