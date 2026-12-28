import Foundation

let usage = """
사용법:
  nonstopctl status [--json]
  nonstopctl on --agent <이름> (--for <길이> | --until <시각>) [--note <하는 일>] [--json]
  nonstopctl off --agent <이름> [--json]
  nonstopctl screen on --agent <이름> (--for <길이> | --until <시각>) [--note <하는 일>] [--json]
  nonstopctl screen off --agent <이름> [--json]

  --for    2h, 90m, 1h30m
  --until  22:30(다음에 돌아오는 시각, 24시간제) 또는 2026-12-29T10:00:00+09:00

「입력 없으면 어둡게」로 검거나 꺼진 화면은 켜지 않아도 캡처하고 조작할 수 있습니다.
screen on은 사람에게 보이도록 원래 밝기로 켜고, 정한 시간 동안 어둡게 하거나 잠그지 않습니다. 이미 잠긴 화면은 풀지 못합니다.
같은 이름으로 다시 켜면 종료 시간이 바뀝니다. 자기 이름으로 켠 것만 끌 수 있습니다.
종료 코드: 0 성공, 1 실패, 64 잘못된 사용법
"""

func exit(printing error: any Error, code: Int32) -> Never {
    FileHandle.standardError.write(Data("nonstopctl: \(error.localizedDescription)\n".utf8))
    exit(code)
}

let request: CommandLineRequest
do throws(CommandLineUsageError) {
    request = try CommandLineRequest(arguments: Array(CommandLine.arguments.dropFirst()), now: .now)
} catch {
    exit(printing: error, code: EX_USAGE)
}

if request.action == .showHelp {
    print(usage)
    exit(EXIT_SUCCESS)
}

do {
    let report = StatusReport(try HelperClient().status(after: request.action))
    print(request.printsJSON ? try report.json() : report.text())
} catch {
    exit(printing: error, code: EXIT_FAILURE)
}
