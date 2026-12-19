package com.mybav.be.config;
import com.mybav.be.service.SwapService;
import org.slf4j.*;
import org.springframework.stereotype.Component;
import org.springframework.scheduling.annotation.*;
@Component
@EnableScheduling
public class SwapMaintenance {
  private static final Logger LOG = LoggerFactory.getLogger(SwapMaintenance.class);
  private final SwapService service;
  public SwapMaintenance(SwapService service) {
    this.service = service;
  }
  @Scheduled(fixedDelay = 3600000, initialDelay = 30000) public void expire() {
    try {
      service.expireDue();
    } catch (Exception e) {
      LOG.error("Could not expire class swap proposals", e);
    }
  }
}