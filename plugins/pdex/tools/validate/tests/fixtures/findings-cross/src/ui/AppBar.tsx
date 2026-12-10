import { styled } from "@mui/material/styles";
import MuiAppBar from "@mui/material/AppBar";

export const NEW_VERSION_BAR_OFFSET = "40px";

// The bar sits below the new-version banner when one is shown.
const AppBar = styled(MuiAppBar)`
  position: fixed;
  left: 0;
  right: 0;
  z-index: 1296;
  top: calc(var(--top, 0px) + ${NEW_VERSION_BAR_OFFSET});
`;

export default AppBar;
