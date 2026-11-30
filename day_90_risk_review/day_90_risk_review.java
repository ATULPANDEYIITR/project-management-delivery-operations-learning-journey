import java.time.Instant;
import java.time.temporal.ChronoUnit;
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
 * Enterprise Risk Review and Governance System
 *
 * Java 17 implementation featuring:
 * - Immutable domain records
 * - Risk assessment policies
 * - Control evaluation
 * - Independent review
 * - Risk treatment
 * - State transitions
 * - Approval and escalation
 * - Audit records
 * - Enterprise reporting
 */

public class RiskReviewSystem {

    enum RiskCategory {
        OPERATIONAL,
        FINANCIAL,
        CYBERSECURITY,
        COMPLIANCE,
        STRATEGIC,
        REPUTATIONAL,
        TECHNOLOGICAL
    }

    enum RiskStatus {
        IDENTIFIED,
        ASSESSED,
        UNDER_REVIEW,
        TREATMENT_PLANNED,
        MITIGATING,
        ACCEPTED,
        CLOSED,
        ESCALATED
    }

    enum Treatment {
        AVOID,
        MITIGATE,
        TRANSFER,
        ACCEPT
    }

    enum Decision {
        APPROVE,
        REASSESS,
        ESCALATE,
        REJECT
    }

    static class RiskException extends RuntimeException {
        RiskException(String message) {
            super(message);
        }
    }

    static class ValidationException extends RiskException {
        ValidationException(String message) {
            super(message);
        }
    }

    static class TransitionException extends RiskException {
        TransitionException(String message) {
            super(message);
        }
    }

    static class AuthorizationException extends RiskException {
        AuthorizationException(String message) {
            super(message);
        }
    }

    record RiskPolicy(
        int lowMax,
        int mediumMax,
        int highMax,
        int criticalMax,
        int maximumAcceptableScore
    ) {
        RiskPolicy {
            if (!(1 <= lowMax &&
                  lowMax < mediumMax &&
                  mediumMax < highMax &&
                  highMax < criticalMax &&
                  criticalMax == 25)) {
                throw new ValidationException(
                    "Invalid classification thresholds."
                );
            }

            if (maximumAcceptableScore < 1 ||
                maximumAcceptableScore > 25) {
                throw new ValidationException(
                    "Invalid acceptance threshold."
                );
            }
        }

        String classify(int score) {
            if (score < 1 || score > 25) {
                throw new ValidationException("Invalid risk score.");
            }

            if (score <= lowMax) return "LOW";
            if (score <= mediumMax) return "MEDIUM";
            if (score <= highMax) return "HIGH";

            return "CRITICAL";
        }
    }

    record Control(
        String id,
        String description,
        double effectiveness,
        boolean implemented,
        String evidenceReference
    ) {
        Control {
            requireText(id, "Control ID");
            requireText(description, "Control description");
            requireText(evidenceReference, "Evidence reference");

            if (!Double.isFinite(effectiveness) ||
                effectiveness < 0 || effectiveness > 1) {
                throw new ValidationException(
                    "Control effectiveness must be between 0 and 1."
                );
            }
        }

        double effectiveReduction() {
            return implemented && !evidenceReference.isBlank()
                ? effectiveness : 0.0;
        }
    }

    record Review(
        String id,
        String riskId,
        String reviewer,
        Decision decision,
        String comments,
        Instant reviewedAt,
        long reviewedVersion
    ) {}

    record AuditEvent(
        String id,
        String riskId,
        String actor,
        String action,
        String details,
        Instant timestamp,
        long version
    ) {}

    record Assessment(
        String riskId,
        int inherentScore,
        String inherentLevel,
        int residualScore,
        String residualLevel,
        int controlCount,
        RiskStatus status,
        long version
    ) {}

    static class Risk {
        private final String id;
        private final String title;
        private final String description;
        private final RiskCategory category;
        private final int likelihood;
        private final int impact;
        private final String owner;
        private final int inherentScore;

        private int residualScore;
        private RiskStatus status;
        private final Map<String, Control> controls = new HashMap<>();

        private Treatment treatment;
        private String mitigationPlan;
        private Instant dueDate;
        private Instant createdAt;
        private Instant updatedAt;
        private long version;

        Risk(
            String title,
            String description,
            RiskCategory category,
            int likelihood,
            int impact,
            String owner
        ) {
            requireText(title, "Risk title");
            requireText(description, "Risk description");
            requireText(owner, "Risk owner");

            Objects.requireNonNull(category);

            if (likelihood < 1 || likelihood > 5 ||
                impact < 1 || impact > 5) {
                throw new ValidationException(
                    "Likelihood and impact must be 1-5."
                );
            }

            this.id = UUID.randomUUID().toString();
            this.title = title;
            this.description = description;
            this.category = category;
            this.likelihood = likelihood;
            this.impact = impact;
            this.owner = owner;

            this.inherentScore = likelihood * impact;
            this.residualScore = inherentScore;

            this.status = RiskStatus.IDENTIFIED;
            this.createdAt = Instant.now();
            this.updatedAt = createdAt;
            this.version = 1;
        }

        String id() {
            return id;
        }

        String title() {
            return title;
        }

        String owner() {
            return owner;
        }

        int inherentScore() {
            return inherentScore;
        }

        int residualScore() {
            return residualScore;
        }

        RiskStatus status() {
            return status;
        }

        long version() {
            return version;
        }

        int controlCount() {
            return controls.size();
        }
    }

    interface ReviewService {
        Review evaluate(
            Risk risk,
            String reviewer,
            Decision decision,
            String comments
        );
    }

    static class IndependentReviewService implements ReviewService {

        private final RiskPolicy policy;
        private final List<Review> reviews = new ArrayList<>();

        IndependentReviewService(RiskPolicy policy) {
            this.policy = policy;
        }

        @Override
        public Review evaluate(
            Risk risk,
            String reviewer,
            Decision decision,
            String comments
        ) {
            requireText(reviewer, "Reviewer");
            requireText(comments, "Review comments");

            if (reviewer.equals(risk.owner)) {
                throw new AuthorizationException(
                    "Risk owner cannot independently review the risk."
                );
            }

            if (risk.status != RiskStatus.UNDER_REVIEW) {
                throw new TransitionException(
                    "Risk is not under review."
                );
            }

            Review review = new Review(
                UUID.randomUUID().toString(),
                risk.id,
                reviewer,
                decision,
                comments,
                Instant.now(),
                risk.version
            );

            reviews.add(review);

            switch (decision) {
                case APPROVE:
                    if (
                        risk.residualScore >
                        policy.maximumAcceptableScore()
                    ) {
                        risk.status = RiskStatus.ESCALATED;
                    } else if (risk.treatment == Treatment.ACCEPT) {
                        risk.status = RiskStatus.ACCEPTED;
                    } else if (risk.treatment != null) {
                        risk.status = RiskStatus.TREATMENT_PLANNED;
                    } else {
                        risk.status = RiskStatus.ASSESSED;
                    }
                    break;

                case REASSESS:
                case REJECT:
                    risk.status = RiskStatus.ASSESSED;
                    break;

                case ESCALATE:
                    risk.status = RiskStatus.ESCALATED;
                    break;
            }

            risk.version++;
            risk.updatedAt = Instant.now();

            return review;
        }

        List<Review> getReviews() {
            return Collections.unmodifiableList(reviews);
        }
    }

    static class RiskManagementService {

        private final RiskPolicy policy;
        private final ReviewService reviewService;

        private final Map<String, Risk> risks = new HashMap<>();
        private final List<AuditEvent> auditLog = new ArrayList<>();

        RiskManagementService(RiskPolicy policy) {
            this.policy = policy;
            this.reviewService = new IndependentReviewService(policy);
        }

        private void audit(
            Risk risk,
            String actor,
            String action,
            String details
        ) {
            requireText(actor, "Actor");

            auditLog.add(new AuditEvent(
                UUID.randomUUID().toString(),
                risk.id,
                actor,
                action,
                details,
                Instant.now(),
                risk.version
            ));
        }

        private Risk getRisk(String id) {
            Risk risk = risks.get(id);

            if (risk == null) {
                throw new ValidationException("Risk does not exist.");
            }

            return risk;
        }

        Risk register(
            String title,
            String description,
            RiskCategory category,
            int likelihood,
            int impact,
            String owner,
            String actor
        ) {
            Risk risk = new Risk(
                title,
                description,
                category,
                likelihood,
                impact,
                owner
            );

            risk.status = RiskStatus.ASSESSED;

            risks.put(risk.id, risk);

            audit(
                risk,
                actor,
                "RISK_REGISTERED",
                "Inherent score: " + risk.inherentScore
            );

            return risk;
        }

        private int calculateResidual(Risk risk) {
            double exposure = risk.inherentScore;

            for (Control control : risk.controls.values()) {
                exposure *= 1 - control.effectiveReduction();
            }

            return Math.max(1, (int) Math.round(exposure));
        }

        void addControl(
            String riskId,
            Control control,
            String actor
        ) {
            Risk risk = getRisk(riskId);

            if (risk.status == RiskStatus.CLOSED ||
                risk.status == RiskStatus.ACCEPTED) {
                throw new TransitionException("Risk is finalized.");
            }

            if (risk.controls.containsKey(control.id())) {
                throw new ValidationException(
                    "Duplicate control identifier."
                );
            }

            risk.controls.put(control.id(), control);
            risk.residualScore = calculateResidual(risk);

            risk.version++;
            risk.updatedAt = Instant.now();

            audit(
                risk,
                actor,
                "CONTROL_ADDED",
                control.description()
            );
        }

        Assessment assess(String riskId) {
            Risk risk = getRisk(riskId);

            return new Assessment(
                risk.id,
                risk.inherentScore,
                policy.classify(risk.inherentScore),
                risk.residualScore,
                policy.classify(risk.residualScore),
                risk.controlCount(),
                risk.status,
                risk.version
            );
        }

        void assignTreatment(
            String riskId,
            Treatment treatment,
            String plan,
            Instant dueDate,
            String actor
        ) {
            Risk risk = getRisk(riskId);

            Objects.requireNonNull(treatment);
            requireText(plan, "Treatment plan");

            if (risk.status == RiskStatus.CLOSED ||
                risk.status == RiskStatus.ACCEPTED) {
                throw new TransitionException("Risk is finalized.");
            }

            if (dueDate != null && !dueDate.isAfter(Instant.now())) {
                throw new ValidationException(
                    "Treatment deadline must be in the future."
                );
            }

            if (treatment == Treatment.ACCEPT &&
                risk.residualScore > policy.maximumAcceptableScore()) {
                throw new ValidationException(
                    "Risk exceeds acceptance threshold."
                );
            }

            risk.treatment = treatment;
            risk.mitigationPlan = plan;
            risk.dueDate = dueDate;
            risk.status = RiskStatus.TREATMENT_PLANNED;

            risk.version++;
            risk.updatedAt = Instant.now();

            audit(
                risk,
                actor,
                "TREATMENT_ASSIGNED",
                treatment + ": " + plan
            );
        }

        void startReview(String riskId, String actor) {
            Risk risk = getRisk(riskId);

            if (!(risk.status == RiskStatus.ASSESSED ||
                  risk.status == RiskStatus.TREATMENT_PLANNED ||
                  risk.status == RiskStatus.MITIGATING ||
                  risk.status == RiskStatus.ESCALATED)) {
                throw new TransitionException(
                    "Review cannot start in this state."
                );
            }

            risk.status = RiskStatus.UNDER_REVIEW;
            risk.version++;
            risk.updatedAt = Instant.now();

            audit(risk, actor, "REVIEW_STARTED", "");
        }

        Review submitReview(
            String riskId,
            String reviewer,
            Decision decision,
            String comments
        ) {
            Risk risk = getRisk(riskId);

            Review review = reviewService.evaluate(
                risk,
                reviewer,
                decision,
                comments
            );

            audit(
                risk,
                reviewer,
                "REVIEW_DECISION",
                decision.toString()
            );

            return review;
        }

        void startMitigation(String riskId, String actor) {
            Risk risk = getRisk(riskId);

            if (risk.status != RiskStatus.TREATMENT_PLANNED ||
                risk.treatment != Treatment.MITIGATE) {
                throw new TransitionException(
                    "Mitigation is not authorized."
                );
            }

            risk.status = RiskStatus.MITIGATING;
            risk.version++;
            risk.updatedAt = Instant.now();

            audit(risk, actor, "MITIGATION_STARTED", "");
        }

        void closeRisk(
            String riskId,
            String evidence,
            String actor
        ) {
            Risk risk = getRisk(riskId);

            requireText(evidence, "Closure evidence");

            if (!(risk.status == RiskStatus.ACCEPTED ||
                  risk.status == RiskStatus.MITIGATING)) {
                throw new TransitionException(
                    "Risk cannot be closed."
                );
            }

            if (risk.status == RiskStatus.MITIGATING &&
                risk.residualScore > policy.maximumAcceptableScore()) {
                throw new ValidationException(
                    "Residual risk exceeds closure threshold."
                );
            }

            risk.status = RiskStatus.CLOSED;
            risk.version++;
            risk.updatedAt = Instant.now();

            audit(risk, actor, "RISK_CLOSED", evidence);
        }

        Map<String, Object> dashboard() {
            Map<String, Integer> levels = new HashMap<>();

            for (String level :
                List.of("LOW", "MEDIUM", "HIGH", "CRITICAL")) {
                levels.put(level, 0);
            }

            int escalated = 0;
            int underReview = 0;
            int overdue = 0;

            Instant now = Instant.now();

            for (Risk risk : risks.values()) {
                String level = policy.classify(risk.residualScore);

                levels.merge(level, 1, Integer::sum);

                if (risk.status == RiskStatus.ESCALATED) {
                    escalated++;
                }

                if (risk.status == RiskStatus.UNDER_REVIEW) {
                    underReview++;
                }

                if (risk.dueDate != null &&
                    risk.dueDate.isBefore(now) &&
                    risk.status != RiskStatus.CLOSED &&
                    risk.status != RiskStatus.ACCEPTED) {
                    overdue++;
                }
            }

            Map<String, Object> result = new HashMap<>();

            result.put("totalRisks", risks.size());
            result.put("levels", Collections.unmodifiableMap(levels));
            result.put("escalated", escalated);
            result.put("underReview", underReview);
            result.put("overdue", overdue);
            result.put("auditEvents", auditLog.size());

            return Collections.unmodifiableMap(result);
        }

        void validateInvariants() {
            for (Risk risk : risks.values()) {
                if (risk.inherentScore < 1 ||
                    risk.inherentScore > 25 ||
                    risk.residualScore < 1 ||
                    risk.residualScore > risk.inherentScore) {
                    throw new IllegalStateException(
                        "Risk invariant violated."
                    );
                }
            }
        }

        List<AuditEvent> auditEvents() {
            return Collections.unmodifiableList(auditLog);
        }
    }

    private static void requireText(String value, String field) {
        if (value == null || value.isBlank()) {
            throw new ValidationException(field + " is required.");
        }
    }

    public static void main(String[] args) {
        try {
            RiskPolicy policy = new RiskPolicy(
                4, 9, 16, 25, 9
            );

            RiskManagementService service =
                new RiskManagementService(policy);

            Risk risk = service.register(
                "Critical infrastructure credential compromise",
                "Compromised credentials may expose operational systems.",
                RiskCategory.CYBERSECURITY,
                4,
                5,
                "Security Operations Manager",
                "Risk Officer"
            );

            service.addControl(
                risk.id(),
                new Control(
                    "CTRL-001",
                    "Multi-factor authentication",
                    0.60,
                    true,
                    "MFA-AUDIT-2026"
                ),
                "Security Manager"
            );

            service.addControl(
                risk.id(),
                new Control(
                    "CTRL-002",
                    "Privileged access monitoring",
                    0.50,
                    true,
                    "PAM-AUDIT-2026"
                ),
                "Security Manager"
            );

            System.out.println("\nRISK ASSESSMENT");
            System.out.println(service.assess(risk.id()));

            service.assignTreatment(
                risk.id(),
                Treatment.MITIGATE,
                "Strengthen privileged access monitoring.",
                Instant.now().plus(30, ChronoUnit.DAYS),
                "Risk Manager"
            );

            service.startReview(risk.id(), "Risk Manager");

            Review review = service.submitReview(
                risk.id(),
                "Independent Auditor",
                Decision.APPROVE,
                "Risk assessment and treatment plan verified."
            );

            System.out.println("\nREVIEW DECISION");
            System.out.println(review);

            System.out.println("\nRISK DASHBOARD");
            System.out.println(service.dashboard());

            service.validateInvariants();

            System.out.println("\nAUDIT EVENTS");
            service.auditEvents().forEach(System.out::println);

            System.out.println("\nAll risk governance validations passed.");

        } catch (RiskException error) {
            System.err.println(
                "Risk management error: " + error.getMessage()
            );
            System.exit(1);
        }
    }
}
