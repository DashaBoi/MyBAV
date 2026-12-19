package com.mybav.be.config;
import com.mybav.be.service.RegistrationAllocationService;
import org.springframework.context.annotation.*;
import org.springframework.scheduling.annotation.*;
import org.slf4j.*;
@Configuration
@EnableScheduling
@Profile("!registration-config & !seed-registration-demo")
public class RegistrationMaintenance {
  private static final Logger LOG = LoggerFactory.getLogger(RegistrationMaintenance.class);
  private final RegistrationAllocationService allocation;
  public RegistrationMaintenance(RegistrationAllocationService allocation) {
    this.allocation = allocation;
  }
  @Scheduled(fixedDelay = 3600000, initialDelay = 60000) public void expire() {
    try {
      allocation.sweep();
    } catch (Exception e) {
      LOG.error("Trial feedback/allocation maintenance failed; next run will resume", e);
    }
  }
}