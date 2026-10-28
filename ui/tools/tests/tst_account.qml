import QtQuick
import QtTest
import Zynith.Native

// Zynith.Native's Account: the account's own name and picture through AccountsService. Run by
// run-account-tests.sh, which puts a stand-in service (mock-accounts.py) on a private session bus — never the
// system's, never a real account.
Item {
    width: 100
    height: 100

    // the runner's scratch directory, from the environment (QML has no getenv; this process's environ is a file)
    readonly property string dir: "file://" + scratchDir.value
    QtObject {
        id: scratchDir
        property string value: ""
        Component.onCompleted: {
            const xhr = new XMLHttpRequest();
            xhr.open("GET", "file:///proc/self/environ", false);
            xhr.send();
            const env = xhr.responseText.split("\0");
            const entry = env.find(e => e.startsWith("ZYNITH_TEST_SCRATCH="));
            value = entry ? entry.slice("ZYNITH_TEST_SCRATCH=".length) : "";
            onTestBus.value = env.includes("ZYNITH_ACCOUNTS_BUS=session") && value !== "";
            noService.value = env.includes("ZYNITH_TEST_NO_SERVICE=1");
        }
    }
    QtObject {
        id: onTestBus
        property bool value: false
    }
    // the runner's second pass: no stand-in on the bus at all
    QtObject {
        id: noService
        property bool value: false
    }

    function readFile(path: string): string {
        const xhr = new XMLHttpRequest();
        xhr.open("GET", path, false);
        xhr.send();
        return xhr.status === 200 || xhr.status === 0 ? xhr.responseText : "";
    }
    function writeFile(path: string, text: string): void {
        const xhr = new XMLHttpRequest();
        xhr.open("PUT", path, false);
        xhr.send(text);
    }
    function picture(name: string): string {
        return scratchDir.value + "/pictures/" + name;
    }
    function control(text: string): void {
        writeFile(dir + "/state/control", text);
    }
    function calls(): var {
        return readFile(dir + "/state/calls.log").split("\n").filter(l => l !== "");
    }

    SignalSpy {
        id: done
        target: Account
        signalName: "finished"
    }

    Image {
        id: shown
        cache: false
        source: Account.iconUrl
    }

    TestCase {
        name: "Account"
        when: windowShown

        // never a real account: only through run-account-tests.sh (the stand-in on a private bus, user "tester")
        function initTestCase() {
            if (!onTestBus.value)
                fail("refusing to run: not on the test bus (run ui/tools/tests/run-account-tests.sh)");
            if (noService.value)
                skip("the pass without a service");
            tryCompare(Account, "state", "ready", 5000);
            if (Account.userName !== "tester")
                fail("refusing to run: the account service is not the stand-in");
        }
        // fail() throws: a test that writes stops here unless this is the stand-in on the test bus
        function guard() {
            if (!onTestBus.value || Account.userName !== "tester")
                fail("refusing to write: not the stand-in account on the test bus");
        }
        function init() {
            // (skip in initTestCase does not stop the functions; here it does)
            if (noService.value)
                skip("the pass without a service");
            guard();
            control("");
            done.clear();
        }
        function settle() {
            tryVerify(() => !Account.busy, 10000, "the change settles");
        }

        function test_0_loads_this_users_account() {
            tryCompare(Account, "state", "ready", 5000);
            verify(Account.available);
            compare(Account.userName, "tester");
            compare(Account.realName, "Test Person");
        }

        function test_name_checks() {
            verify(Account.checkName("") !== "", "empty");
            verify(Account.checkName("   ") !== "", "blank");
            verify(Account.checkName("Ada: Lovelace") !== "", "colon ends a passwd field");
            verify(Account.checkName("Ada, Lovelace") !== "", "comma starts the next GECOS field");
            verify(Account.checkName("Ada\nLovelace") !== "", "line break");
            verify(Account.checkName("x".repeat(256)) !== "", "too long");
            compare(Account.checkName("Ada Lovelace"), "");
            compare(Account.checkName("Zoë Ñúñez-O'Brien"), "", "letters beyond ASCII");
        }

        function test_name_change_reaches_the_account_and_reads_back() {
            guard();
            const before = calls().length;
            compare(Account.setRealName("  Ada Lovelace  "), "");
            done.wait(5000);
            compare(done.signalArguments[0][0], "name");
            compare(done.signalArguments[0][1], true, done.signalArguments[0][2]);
            compare(Account.realName, "Ada Lovelace", "trimmed, and what the service now says");
            compare(calls().slice(before), ["SetRealName Ada Lovelace"]);
        }

        function test_an_invalid_name_is_never_sent() {
            guard();
            const before = calls().length;
            verify(Account.setRealName("a:b") !== "");
            wait(200);
            compare(calls().length, before);
            compare(done.count, 0);
        }

        function test_picture_is_prepared_and_reaches_the_account() {
            guard();
            compare(Account.setPicture("file://" + picture("big.jpg")), "");
            verify(Account.busy, "busy while it is prepared and sent");
            compare(Account.pending, "picture");
            done.wait(10000);
            compare(done.signalArguments[0][1], true, done.signalArguments[0][2]);
            verify(Account.iconFile.endsWith("/icons/tester"));
            verify(Account.iconUrl !== "");
            tryCompare(shown, "status", Image.Ready, 5000);
            compare(shown.implicitWidth, 512, "a square of the picture's centre");
            compare(shown.implicitHeight, 512);
        }

        function test_a_new_picture_gets_a_new_url() {
            guard();
            const first = Account.iconUrl;
            compare(Account.setPicture(picture("wide.png")), "");
            done.wait(10000);
            compare(done.signalArguments[0][1], true, done.signalArguments[0][2]);
            verify(Account.iconUrl !== first, "the image cache cannot serve the old picture");
        }

        function test_invalid_pictures_are_refused_before_sending() {
            guard();
            const before = calls().length;
            verify(Account.setPicture(picture("fake.png")).includes("not a picture"), "text named .png");
            verify(Account.setPicture(picture("tiny.png")).includes("too small"));
            verify(Account.setPicture(picture("empty.png")).includes("empty"));
            verify(Account.setPicture(picture("missing.png")).includes("does not exist"));
            verify(Account.setPicture(scratchDir.value + "/pictures").includes("not a file"));
            verify(Account.setPicture("") !== "");
            wait(200);
            compare(calls().length, before);
        }

        function test_denied_change_is_reported_and_changes_nothing() {
            guard();
            const name = Account.realName;
            control("deny");
            compare(Account.setRealName("Someone Else"), "");
            done.wait(5000);
            compare(done.signalArguments[0][1], false);
            verify(done.signalArguments[0][2].startsWith("Not allowed"), done.signalArguments[0][2]);
            compare(Account.realName, name);
            compare(Account.setPicture(picture("wide.png")), "");
            done.wait(10000);
            compare(done.signalArguments[1][1], false, "a denied picture is not success either");
        }

        function test_accepted_but_not_kept_is_not_success() {
            guard();
            control("ignore");
            compare(Account.setRealName("Never Kept"), "");
            done.wait(5000);
            compare(done.signalArguments[0][1], false, "the read-back decides, not the call");
            verify(Account.realName !== "Never Kept");
        }

        function test_rapid_edits_send_the_first_and_the_last() {
            guard();
            control("delay=400");
            const before = calls().length;
            for (const n of ["Rapid A", "Rapid B", "Rapid C", "Rapid D"])
                compare(Account.setRealName(n), "");
            settle();
            compare(calls().slice(before), ["SetRealName Rapid A", "SetRealName Rapid D"]);
            compare(done.count, 2);
            compare(Account.realName, "Rapid D");
        }

        function test_remove_picture() {
            guard();
            compare(Account.removePicture(), "");
            done.wait(5000);
            compare(done.signalArguments[0][1], true, done.signalArguments[0][2]);
            compare(Account.iconUrl, "");
        }

        function test_z_identity_never_changes() {
            compare(Account.userName, "tester");
            for (const c of calls())
                verify(c.startsWith("SetRealName ") || c.startsWith("SetIconFile "), "only the name and the picture: " + c);
        }
    }

    // no AccountsService on the bus at all
    TestCase {
        name: "AccountMissing"
        when: windowShown

        function initTestCase() {
            if (!onTestBus.value)
                fail("refusing to run: not on the test bus (run ui/tools/tests/run-account-tests.sh)");
            if (!noService.value)
                skip("the pass with a service");
        }
        function test_unavailable_is_said_and_nothing_pretends() {
            tryCompare(Account, "state", "unavailable", 5000);
            verify(!Account.available);
            verify(Account.unavailableReason.includes("AccountsService"), Account.unavailableReason);
            verify(Account.setRealName("Ada") !== "", "refused, not silently kept somewhere else");
            verify(Account.setPicture(picture("wide.png")) !== "");
            verify(!Account.busy);
        }
    }
}
