import java.time.Instant;
import java.util.ArrayList;
import java.util.Collections;
import java.util.EnumMap;
import java.util.HashMap;
import java.util.HashSet;
import java.util.List;
import java.util.Map;
import java.util.Objects;
import java.util.Set;
import java.util.UUID;

/*
 * Enterprise Budget Change Management.
 *
 * Java 17.
 * No external dependencies.
 *
 * Features:
 * - Immutable domain identifiers
 * - Budget baseline control
 * - Change request state transitions
 * - Approval policies
 * - Segregation of duties
 * - Financial status checks
 * - Optimistic concurrency
 * - Atomic budget reallocation
 * - Audit events
 * - Enterprise reporting
 */

public class BudgetGovernance {

    enum ChangeType {
        INCREASE,
        DECREASE,
        REALLOCATION
    }

    enum Status {
        DRAFT,
        SUBMITTED,
        APPROVED,
        REJECTED,
        IMPLEMENTED,
        CANCELLED
    }

    enum Role {
        MANAGER,
        FINANCE,
        DIRECTOR
    }

    enum CheckState {
        PENDING,
        PASSED,
        FAILED
    }

    static class BudgetException extends RuntimeException {
        BudgetException(String message) {
            super(message);
        }
    }

    static class ValidationException extends BudgetException {
        ValidationException(String message) {
            super(message);
        }
    }

    static class AuthorizationException extends BudgetException {
        AuthorizationException(String message) {
            super(message);
        }
    }

    static class StateException extends BudgetException {
        StateException(String message) {
            super(message);
        }
    }

    static class ConcurrencyException extends BudgetException {
        ConcurrencyException(String message) {
            super(message);
        }
    }

    static long positiveAmount(long amount) {
        if (amount <= 0) {
            throw new ValidationException(
                "Amount must be positive"
            );
        }

        return amount;
    }

    static String requiredText(String value, String field) {
        if (
            value == null ||
            value.isBlank() ||
            value.length() > 250
        ) {
            throw new ValidationException(
                "Invalid " + field
            );
        }

        return value.trim();
    }

    record Approval(
        String approver,
        Role role,
        boolean approved,
        String comments,
        Instant timestamp
    ) {
        Approval {
            requiredText(approver, "approver");
            Objects.requireNonNull(role);
            comments = comments == null ? "" : comments;
            Objects.requireNonNull(timestamp);
        }
    }

    record AuditEvent(
        long sequence,
        String action,
        String reference,
        String details,
        Instant timestamp
    ) {}

    record StatusCheck(
        String name,
        CheckState state,
        String details,
        Instant timestamp
    ) {
        StatusCheck {
            requiredText(name, "check name");
            Objects.requireNonNull(state);
            details = details == null ? "" : details;
            Objects.requireNonNull(timestamp);
        }
    }

    static class BudgetLine {

        private final String code;
        private final String name;
        private final String department;

        private long baseline;
        private long actual;
        private long committed;
        private long contingency;

        private long version = 1;

        BudgetLine(
            String code,
            String name,
            String department,
            long baseline,
            long actual,
            long committed,
            long contingency
        ) {
            this.code = requiredText(code, "budget code");
            this.name = requiredText(name, "budget name");
            this.department = requiredText(
                department,
                "department"
            );

            if (
                baseline < 0 ||
                actual < 0 ||
                committed < 0 ||
                contingency < 0
            ) {
                throw new ValidationException(
                    "Budget values cannot be negative"
                );
            }

            this.baseline = baseline;
            this.actual = actual;
            this.committed = committed;
            this.contingency = contingency;

            if (available() < 0) {
                throw new ValidationException(
                    "Initial allocation is insufficient"
                );
            }
        }

        long available() {
            return Math.addExact(
                Math.addExact(baseline, contingency),
                -Math.addExact(actual, committed)
            );
        }

        long forecast() {
            return Math.addExact(actual, committed);
        }

        double utilization() {
            long allocation = Math.addExact(
                baseline,
                contingency
            );

            if (allocation == 0) {
                return 0.0;
            }

            return forecast() * 100.0 / allocation;
        }

        String code() {
            return code;
        }

        String name() {
            return name;
        }

        String department() {
            return department;
        }

        long baseline() {
            return baseline;
        }

        long actual() {
            return actual;
        }

        long committed() {
            return committed;
        }

        long contingency() {
            return contingency;
        }

        long version() {
            return version;
        }
    }

    static class ChangeRequest {

        private final String id;
        private final String sourceCode;
        private final String destinationCode;

        private final ChangeType type;
        private final long amount;
        private final String requester;
        private final String reason;

        private final long sourceVersion;
        private final Long destinationVersion;

        private Status status = Status.DRAFT;

        private final List<Approval> approvals =
            new ArrayList<>();

        private final Map<String, StatusCheck> checks =
            new HashMap<>();

        private String rejectionReason;
        private Instant implementedAt;

        ChangeRequest(
            String sourceCode,
            String destinationCode,
            ChangeType type,
            long amount,
            String requester,
            String reason,
            long sourceVersion,
            Long destinationVersion
        ) {
            this.id = UUID.randomUUID().toString();
            this.sourceCode = sourceCode;
            this.destinationCode = destinationCode;
            this.type = type;
            this.amount = amount;
            this.requester = requester;
            this.reason = reason;
            this.sourceVersion = sourceVersion;
            this.destinationVersion = destinationVersion;
        }

        String id() {
            return id;
        }

        Status status() {
            return status;
        }

        List<Approval> approvals() {
            return Collections.unmodifiableList(approvals);
        }

        Map<String, StatusCheck> checks() {
            return Collections.unmodifiableMap(checks);
        }
    }

    interface ApprovalRule {
        Set<Role> requiredRoles(long amount);
    }

    static class ThresholdApprovalRule
        implements ApprovalRule {

        @Override
        public Set<Role> requiredRoles(long amount) {
            if (amount <= 1000000) {
                return Set.of(Role.MANAGER);
            }

            if (amount <= 5000000) {
                return Set.of(
                    Role.MANAGER,
                    Role.FINANCE
                );
            }

            return Set.of(
                Role.MANAGER,
                Role.FINANCE,
                Role.DIRECTOR
            );
        }
    }

    static class ApprovalService {

        private final ApprovalRule rule;

        ApprovalService(ApprovalRule rule) {
            this.rule = Objects.requireNonNull(rule);
        }

        Set<Role> requiredRoles(long amount) {
            return rule.requiredRoles(amount);
        }

        boolean isApproved(ChangeRequest request) {
            Set<Role> completed = new HashSet<>();

            for (Approval approval : request.approvals) {
                if (!approval.approved()) {
                    return false;
                }

                completed.add(approval.role());
            }

            return completed.containsAll(
                requiredRoles(request.amount)
            );
        }

        void approve(
            ChangeRequest request,
            String approver,
            Role role,
            String comments
        ) {
            if (request.status != Status.SUBMITTED) {
                throw new StateException(
                    "Request is not awaiting approval"
                );
            }

            approver = requiredText(approver, "approver");

            if (approver.equals(request.requester)) {
                throw new AuthorizationException(
                    "Self-approval is prohibited"
                );
            }

            if (!requiredRoles(request.amount).contains(role)) {
                throw new AuthorizationException(
                    "Role is not authorized"
                );
            }

            if (
                request.approvals.stream()
                    .anyMatch(a -> a.role() == role)
            ) {
                throw new AuthorizationException(
                    "Role has already decided"
                );
            }

            request.approvals.add(
                new Approval(
                    approver,
                    role,
                    true,
                    comments,
                    Instant.now()
                )
            );

            if (isApproved(request)) {
                request.status = Status.APPROVED;
            }
        }

        void reject(
            ChangeRequest request,
            String approver,
            Role role,
            String reason
        ) {
            if (request.status != Status.SUBMITTED) {
                throw new StateException(
                    "Request is not awaiting approval"
                );
            }

            approver = requiredText(approver, "approver");
            reason = requiredText(reason, "rejection reason");

            if (approver.equals(request.requester)) {
                throw new AuthorizationException(
                    "Requester cannot reject their own request"
                );
            }

            if (!requiredRoles(request.amount).contains(role)) {
                throw new AuthorizationException(
                    "Role is not authorized"
                );
            }

            if (
                request.approvals.stream()
                    .anyMatch(a -> a.role() == role)
            ) {
                throw new AuthorizationException(
                    "Role has already decided"
                );
            }

            request.approvals.add(
                new Approval(
                    approver,
                    role,
                    false,
                    reason,
                    Instant.now()
                )
            );

            request.rejectionReason = reason;
            request.status = Status.REJECTED;
        }
    }

    static class BudgetService {

        private final String organization;

        private final Map<String, BudgetLine> lines =
            new HashMap<>();

        private final Map<String, ChangeRequest> requests =
            new HashMap<>();

        private final List<AuditEvent> audit =
            new ArrayList<>();

        private final ApprovalService approvalService;

        private long auditSequence = 0;

        BudgetService(String organization) {
            this.organization = requiredText(
                organization,
                "organization"
            );

            this.approvalService = new ApprovalService(
                new ThresholdApprovalRule()
            );
        }

        private void audit(
            String action,
            String reference,
            String details
        ) {
            audit.add(
                new AuditEvent(
                    ++auditSequence,
                    action,
                    reference,
                    details,
                    Instant.now()
                )
            );
        }

        void addBudgetLine(BudgetLine line) {
            if (lines.containsKey(line.code())) {
                throw new ValidationException(
                    "Duplicate budget code"
                );
            }

            lines.put(line.code(), line);

            audit(
                "BUDGET_CREATED",
                line.code(),
                Long.toString(line.baseline())
            );
        }

        ChangeRequest createChange(
            String sourceCode,
            ChangeType type,
            long amount,
            String requester,
            String reason,
            String destinationCode
        ) {
            positiveAmount(amount);

            requester = requiredText(requester, "requester");
            reason = requiredText(reason, "justification");

            BudgetLine source = getLine(sourceCode);

            BudgetLine destination = null;

            if (type == ChangeType.REALLOCATION) {
                if (destinationCode == null) {
                    throw new ValidationException(
                        "Destination is required"
                    );
                }

                destination = getLine(destinationCode);

                if (sourceCode.equals(destinationCode)) {
                    throw new ValidationException(
                        "Source and destination must differ"
                    );
                }

                if (!source.department().equals(
                    destination.department()
                )) {
                    throw new ValidationException(
                        "Cross-department transfer is prohibited"
                    );
                }

                if (amount > source.available()) {
                    throw new ValidationException(
                        "Insufficient available funds"
                    );
                }
            } else if (destinationCode != null) {
                throw new ValidationException(
                    "Destination only applies to reallocations"
                );
            }

            if (
                type == ChangeType.DECREASE &&
                amount > source.baseline()
            ) {
                throw new ValidationException(
                    "Reduction exceeds baseline"
                );
            }

            ChangeRequest request = new ChangeRequest(
                sourceCode,
                destinationCode,
                type,
                amount,
                requester,
                reason,
                source.version(),
                destination == null
                    ? null
                    : destination.version()
            );

            requests.put(request.id(), request);

            audit(
                "CHANGE_CREATED",
                request.id(),
                type.toString()
            );

            return request;
        }

        void submit(String requestId) {
            ChangeRequest request = getRequest(requestId);

            if (request.status != Status.DRAFT) {
                throw new StateException(
                    "Only draft requests can be submitted"
                );
            }

            request.status = Status.SUBMITTED;

            audit(
                "CHANGE_SUBMITTED",
                requestId,
                "Submitted"
            );
        }

        void approve(
            String requestId,
            String approver,
            Role role,
            String comments
        ) {
            ChangeRequest request = getRequest(requestId);

            approvalService.approve(
                request,
                approver,
                role,
                comments
            );

            audit(
                "APPROVAL_RECORDED",
                requestId,
                role.toString()
            );
        }

        void reject(
            String requestId,
            String approver,
            Role role,
            String reason
        ) {
            ChangeRequest request = getRequest(requestId);

            approvalService.reject(
                request,
                approver,
                role,
                reason
            );

            audit(
                "CHANGE_REJECTED",
                requestId,
                reason
            );
        }

        void updateStatusCheck(
            String requestId,
            String name,
            CheckState state,
            String details
        ) {
            ChangeRequest request = getRequest(requestId);

            if (request.status != Status.SUBMITTED) {
                throw new StateException(
                    "Checks require a submitted request"
                );
            }

            StatusCheck check = new StatusCheck(
                name,
                state,
                details,
                Instant.now()
            );

            request.checks.put(name, check);

            audit(
                "STATUS_CHECK_UPDATED",
                requestId,
                name + ":" + state
            );
        }

        boolean eligibleForImplementation(
            ChangeRequest request
        ) {
            return request.status == Status.APPROVED
                && approvalService.isApproved(request)
                && request.checks.values().stream().allMatch(
                    check -> check.state() == CheckState.PASSED
                );
        }

        void implement(String requestId) {
            ChangeRequest request = getRequest(requestId);

            if (!eligibleForImplementation(request)) {
                throw new StateException(
                    "Governance eligibility requirements not satisfied"
                );
            }

            BudgetLine source = getLine(request.sourceCode);

            BudgetLine destination =
                request.destinationCode == null
                    ? null
                    : getLine(request.destinationCode);

            if (source.version() != request.sourceVersion) {
                throw new ConcurrencyException(
                    "Source allocation has changed"
                );
            }

            if (
                destination != null &&
                destination.version() != request.destinationVersion
            ) {
                throw new ConcurrencyException(
                    "Destination allocation has changed"
                );
            }

            long newSource = source.baseline;
            long newDestination = destination == null
                ? 0
                : destination.baseline;

            try {
                switch (request.type) {
                    case INCREASE -> newSource = Math.addExact(
                        newSource,
                        request.amount
                    );

                    case DECREASE -> {
                        newSource -= request.amount;

                        if (
                            newSource <
                            Math.addExact(
                                source.actual,
                                source.committed
                            )
                        ) {
                            throw new ValidationException(
                                "Reduction violates existing obligations"
                            );
                        }
                    }

                    case REALLOCATION -> {
                        if (request.amount > source.available()) {
                            throw new ConcurrencyException(
                                "Insufficient source allocation"
                            );
                        }

                        newSource -= request.amount;

                        newDestination = Math.addExact(
                            newDestination,
                            request.amount
                        );
                    }
                }
            } catch (ArithmeticException exception) {
                throw new ValidationException(
                    "Financial arithmetic overflow"
                );
            }

            // Apply all changes after validation.
            source.baseline = newSource;
            source.version++;

            if (destination != null) {
                destination.baseline = newDestination;
                destination.version++;
            }

            request.status = Status.IMPLEMENTED;
            request.implementedAt = Instant.now();

            audit(
                "CHANGE_IMPLEMENTED",
                requestId,
                request.type.toString()
            );
        }

        void recordExpenditure(
            String code,
            long amount,
            boolean committed
        ) {
            positiveAmount(amount);

            BudgetLine line = getLine(code);

            if (amount > line.available()) {
                throw new ValidationException(
                    "Expenditure exceeds available budget"
                );
            }

            if (committed) {
                line.committed = Math.addExact(
                    line.committed,
                    amount
                );
            } else {
                line.actual = Math.addExact(
                    line.actual,
                    amount
                );
            }

            line.version++;

            audit(
                "EXPENDITURE_RECORDED",
                code,
                Long.toString(amount)
            );
        }

        private BudgetLine getLine(String code) {
            BudgetLine line = lines.get(code);

            if (line == null) {
                throw new ValidationException(
                    "Unknown budget code: " + code
                );
            }

            return line;
        }

        private ChangeRequest getRequest(String id) {
            ChangeRequest request = requests.get(id);

            if (request == null) {
                throw new ValidationException(
                    "Unknown change request"
                );
            }

            return request;
        }

        void printReport() {
            long totalBaseline = 0;
            long totalActual = 0;
            long totalCommitted = 0;

            System.out.println(
                "\nBUDGET REPORT: " + organization
            );

            System.out.printf(
                "%-12s %-25s %14s %14s %14s %10s%n",
                "CODE",
                "NAME",
                "BASELINE",
                "FORECAST",
                "AVAILABLE",
                "UTIL %"
            );

            for (BudgetLine line : lines.values()) {
                totalBaseline = Math.addExact(
                    totalBaseline,
                    line.baseline
                );

                totalActual = Math.addExact(
                    totalActual,
                    line.actual
                );

                totalCommitted = Math.addExact(
                    totalCommitted,
                    line.committed
                );

                System.out.printf(
                    "%-12s %-25s %14d %14d %14d %9.2f%%%n",
                    line.code,
                    line.name,
                    line.baseline,
                    line.forecast(),
                    line.available(),
                    line.utilization()
                );
            }

            System.out.println("\nTOTAL BASELINE: " + totalBaseline);
            System.out.println("TOTAL ACTUAL: " + totalActual);
            System.out.println(
                "TOTAL COMMITTED: " + totalCommitted
            );

            Map<Status, Long> counts =
                new EnumMap<>(Status.class);

            for (ChangeRequest request : requests.values()) {
                counts.merge(
                    request.status,
                    1L,
                    Long::sum
                );
            }

            System.out.println("\nREQUEST STATUS COUNTS");

            counts.forEach(
                (status, count) ->
                    System.out.println(status + ": " + count)
            );

            System.out.println(
                "AUDIT EVENTS: " + audit.size()
            );
        }
    }

    public static void main(String[] args) {
        try {
            BudgetService service = new BudgetService(
                "Enterprise Technology Division"
            );

            service.addBudgetLine(
                new BudgetLine(
                    "IT-101",
                    "Cloud Infrastructure",
                    "Technology",
                    50000000,
                    15000000,
                    5000000,
                    2500000
                )
            );

            service.addBudgetLine(
                new BudgetLine(
                    "IT-102",
                    "Cybersecurity",
                    "Technology",
                    30000000,
                    10000000,
                    2500000,
                    0
                )
            );

            // Additional allocation.
            ChangeRequest increase = service.createChange(
                "IT-101",
                ChangeType.INCREASE,
                7500000,
                "project.manager",
                "Additional cloud capacity",
                null
            );

            service.submit(increase.id());

            service.updateStatusCheck(
                increase.id(),
                "FundingVerification",
                CheckState.PASSED,
                "Funding confirmed"
            );

            service.approve(
                increase.id(),
                "finance.manager",
                Role.MANAGER,
                "Operational need accepted"
            );

            service.approve(
                increase.id(),
                "finance.controller",
                Role.FINANCE,
                "Budget availability confirmed"
            );

            service.implement(increase.id());

            // Reallocation within the Technology department.
            ChangeRequest transfer = service.createChange(
                "IT-102",
                ChangeType.REALLOCATION,
                2000000,
                "department.manager",
                "Transfer surplus to cloud operations",
                "IT-101"
            );

            service.submit(transfer.id());

            service.updateStatusCheck(
                transfer.id(),
                "AccountingValidation",
                CheckState.PASSED,
                "Accounting review complete"
            );

            service.approve(
                transfer.id(),
                "operations.manager",
                Role.MANAGER,
                "Approved"
            );

            service.approve(
                transfer.id(),
                "finance.controller",
                Role.FINANCE,
                "Approved"
            );

            service.implement(transfer.id());

            service.recordExpenditure(
                "IT-101",
                1000000,
                false
            );

            service.printReport();

            System.out.println(
                "\nAll enterprise budget checks passed."
            );

        } catch (BudgetException exception) {
            System.err.println(
                "BUDGET ERROR: " + exception.getMessage()
            );

            System.exit(1);

        } catch (ArithmeticException exception) {
            System.err.println(
                "FINANCIAL ARITHMETIC ERROR: " +
                exception.getMessage()
            );

            System.exit(1);
        }
    }
}
